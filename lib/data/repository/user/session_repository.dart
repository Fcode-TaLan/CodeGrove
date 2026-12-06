import 'dart:async';

import 'package:codegrove/data/api/flarum_api_client.dart';
import 'package:codegrove/data/api/flarum_auth.dart';
import 'package:codegrove/data/api/flarum_transport_error.dart';
import 'package:codegrove/data/api/services/auth_api.dart';
import 'package:codegrove/data/auth/auth_storage.dart';
import 'package:codegrove/data/model/two_factor.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/repository/user/forum_permission_service.dart';
import 'package:codegrove/data/repository/user/user_repository.dart';
import 'package:codegrove/data/session/session_state.dart';
import 'package:codegrove/utils/log_util.dart';

enum UserRepoState { unknown, notLogin, checkingToken, loggedIn, expired }

/// 登录失败的原因。
enum LoginFailure {
  /// 账号 / 密码错误、网络错误或服务端返回了无法识别的响应。
  unknown,

  /// 登录成功但拉取用户信息失败。
  userInfo,

  /// 账号已开启两步验证，需要输入动态码或恢复码。
  twoFactorRequired,

  /// 两步验证令牌不正确。
  twoFactorIncorrect,
}

/// 登录结果：成功或携带失败原因。
class LoginOutcome {
  const LoginOutcome.success() : failure = null;

  const LoginOutcome.failure(this.failure);

  final LoginFailure? failure;

  bool get isSuccess => failure == null;
  bool get isFailure => failure != null;

  bool get needsTwoFactor =>
      failure == LoginFailure.twoFactorRequired ||
      failure == LoginFailure.twoFactorIncorrect;
}

class SessionRepository {
  SessionRepository(
    this.authApi,
    this.apiClient,
    this.userRepository,
    this.permissionService,
    this.sessionState, {
    AuthStorage? storage,
  }) : storage = storage ?? AuthStorage();

  final AuthApi authApi;
  final FlarumApiClient apiClient;
  final UserRepository userRepository;
  final ForumPermissionService permissionService;
  final SessionState sessionState;
  final AuthStorage storage;

  UserRepoState _state = UserRepoState.unknown;
  UserInfo? _user;
  bool _canUpload = false;
  bool _setupCalled = false;
  bool _isLoggingOut = false;
  Future<void>? _setupTask;
  Future<bool>? _refreshTask;
  Timer? _refreshTimer;

  static const refreshInterval = Duration(minutes: 15);

  UserRepoState get state => _state;
  bool get isLogin => _state == UserRepoState.loggedIn;
  UserInfo? get user => _user;
  int get userId => int.tryParse(storage.userId ?? '') ?? -1;

  Future<void> setup() async {
    final activeTask = _setupTask;
    if (activeTask != null) return activeTask;

    final task = _performSetup();
    _setupTask = task;
    try {
      await task;
    } finally {
      if (identical(_setupTask, task)) _setupTask = null;
    }
  }

  Future<void> _performSetup() async {
    if (_setupCalled) {
      LogUtil.debug('[SessionRepository] setup already called');
      return;
    }
    _setupCalled = true;
    if (!storage.hasLogin || storage.userId == null) {
      _setNotLogin();
      return;
    }

    _state = UserRepoState.checkingToken;
    _publish();
    apiClient.setAuth(await storage.authToken);
    final cached = await userRepository.getCachedByNameOrId(storage.userId!);
    if (cached != null) {
      _user = cached;
      _state = UserRepoState.loggedIn;
      _publish();
    }
    final legacyUsername = storage.username;
    final legacyPassword = await storage.takeLegacyPassword();

    try {
      final authInvalid = await _fetchCurrentUser();
      if (authInvalid &&
          legacyUsername != null &&
          legacyUsername.isNotEmpty &&
          legacyPassword != null &&
          legacyPassword.isNotEmpty) {
        await login(legacyUsername, legacyPassword);
      }
      unawaited(refreshPermissions());
    } catch (error, stackTrace) {
      LogUtil.errorE('[SessionRepository] setup failed', error, stackTrace);
      await _clearLogin();
    }
  }

  Future<bool> _fetchCurrentUser() async {
    try {
      final current = await userRepository.fetchAndCache(storage.userId ?? '0');
      if (current == null) {
        await _clearLogin();
        return true;
      }
      _user = current;
      _state = UserRepoState.loggedIn;
      _publish();
      return false;
    } on FlarumTransportError catch (error, stackTrace) {
      LogUtil.errorE(
        '[SessionRepository] fetch current user failed',
        error,
        stackTrace,
      );
      if (error.isAuthExpired) {
        await _clearLogin();
        return true;
      }
      return false;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[SessionRepository] fetch current user failed',
        error,
        stackTrace,
      );
      return false;
    }
  }

  /// 登录。返回 `true` 表示成功；失败（含需要两步验证）统一返回 `false`。
  ///
  /// 需要区分「账号密码错误」与「需要两步验证令牌」的调用方
  /// 请使用 [loginWithTwoFactor]。
  Future<bool> login(
    String username,
    String password, {
    bool autoRelogin = true,
    String? twoFactorToken,
  }) async {
    final result = await loginWithTwoFactor(
      username,
      password,
      twoFactorToken: twoFactorToken,
    );
    return result.isSuccess;
  }

  /// 登录并返回结构化结果。
  ///
  /// 账号开启了两步验证（ianm-twofactor）时，首次调用（不带令牌）会返回
  /// [LoginFailure.twoFactorRequired]；携带错误令牌时返回
  /// [LoginFailure.twoFactorIncorrect]。调用方据此弹出令牌输入框并重试，
  /// 而不是把它当成账号密码错误。
  Future<LoginOutcome> loginWithTwoFactor(
    String username,
    String password, {
    String? twoFactorToken,
    bool remember = true,
  }) async {
    final previousAuth = apiClient.auth;
    var temporaryAuthApplied = false;
    try {
      final response = await authApi.login(
        identification: username,
        password: password,
        remember: remember,
        twoFactorToken: twoFactorToken,
      );
      if (response == null) return const LoginOutcome.failure(LoginFailure.unknown);

      apiClient.setAuth(FlarumAuthToken.access(response.token));
      temporaryAuthApplied = true;
      final current = await userRepository.fetchAndCache(
        response.userId.toString(),
      );
      if (current == null) {
        apiClient.setAuth(previousAuth);
        return const LoginOutcome.failure(LoginFailure.userInfo);
      }

      await storage.saveLogin(
        token: response.token,
        userId: response.userId.toString(),
        authKind: FlarumAuthKind.accessToken,
        username: username,
      );
      _user = current;
      _state = UserRepoState.loggedIn;
      _publish();
      await refreshPermissions();
      return const LoginOutcome.success();
    } on TwoFactorLoginException catch (error) {
      if (temporaryAuthApplied) apiClient.setAuth(previousAuth);
      return LoginOutcome.failure(
        error.isRequired
            ? LoginFailure.twoFactorRequired
            : LoginFailure.twoFactorIncorrect,
      );
    } catch (error, stackTrace) {
      LogUtil.errorE('[SessionRepository] login failed', error, stackTrace);
      if (temporaryAuthApplied) apiClient.setAuth(previousAuth);
      return const LoginOutcome.failure(LoginFailure.unknown);
    }
  }

  /// 注册新账号并在成功后自动登录。
  ///
  /// 返回 `RepoResult<void>`：失败时 `error.validationErrors` 以字段名
  /// （`username` / `email` / `password` / `nickname` / `inviteCode`）为键，
  /// 可直接映射到表单字段。注册成功但自动登录失败时仍视为成功，
  /// 调用方应引导用户手动登录。
  Future<RepoResult<void>> register({
    required String username,
    required String email,
    required String password,
    String? nickname,
    String? inviteCode,
    String? turnstileToken,
  }) async {
    try {
      await authApi.register(
        username: username,
        email: email,
        password: password,
        nickname: nickname,
        inviteCode: inviteCode,
        turnstileToken: turnstileToken,
      );
    } on FlarumTransportError catch (error, stackTrace) {
      LogUtil.errorE('[SessionRepository] register failed', error, stackTrace);
      return RepoResult.failure(RepoError.fromTransport(error));
    } catch (error, stackTrace) {
      LogUtil.errorE('[SessionRepository] register failed', error, stackTrace);
      return RepoResult.failure(RepoError.unknown(error, stackTrace));
    }

    // 账号已创建；自动登录失败不影响注册结果。
    final loggedIn = await login(username, password, autoRelogin: true);
    if (!loggedIn) {
      LogUtil.info(
        '[SessionRepository] registered "$username" but auto-login failed',
      );
    }
    return const RepoResult.success(null);
  }

  /// 请求重置密码邮件。
  Future<RepoResult<void>> requestPasswordReset({
    required String email,
    String? turnstileToken,
  }) async {
    try {
      await authApi.forgotPassword(email: email, turnstileToken: turnstileToken);
      return const RepoResult.success(null);
    } on FlarumTransportError catch (error, stackTrace) {
      LogUtil.errorE(
        '[SessionRepository] request password reset failed',
        error,
        stackTrace,
      );
      return RepoResult.failure(RepoError.fromTransport(error));
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[SessionRepository] request password reset failed',
        error,
        stackTrace,
      );
      return RepoResult.failure(RepoError.unknown(error, stackTrace));
    }
  }

  Future<bool> refreshCurrentUser() async {
    final activeTask = _refreshTask;
    if (activeTask != null) return activeTask;
    final task = _refreshCurrentUser();
    _refreshTask = task;
    try {
      return await task;
    } finally {
      if (identical(_refreshTask, task)) _refreshTask = null;
    }
  }

  Future<bool> _refreshCurrentUser() async {
    if (!isLogin || storage.userId == null) return false;
    try {
      final current = await userRepository.fetchAndCache(storage.userId!);
      if (current == null) return false;
      _user = current;
      _state = UserRepoState.loggedIn;
      _publish();
      await refreshPermissions();
      return true;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[SessionRepository] refresh current user failed',
        error,
        stackTrace,
      );
      return false;
    }
  }

  Future<void> logout() async {
    if (_isLoggingOut) return;
    _isLoggingOut = true;
    try {
      await authApi.logout();
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[SessionRepository] remote logout failed',
        error,
        stackTrace,
      );
    } finally {
      await _clearLogin();
      _isLoggingOut = false;
    }
  }

  Future<void> refreshPermissions() async {
    _canUpload = await permissionService.canUpload(authenticated: isLogin);
    _publish();
  }

  Future<void> _clearLogin() async {
    _state = UserRepoState.expired;
    _publish();
    await storage.clear();
    apiClient.clearAuth();
    _canUpload = false;
    _setNotLogin();
  }

  void _setNotLogin() {
    _user = null;
    _state = UserRepoState.notLogin;
    _canUpload = false;
    _publish();
  }

  void _publish() {
    _updateRefreshTimer();
    sessionState.publish(
      SessionSnapshot(
        status: switch (_state) {
          UserRepoState.unknown => SessionStatus.unknown,
          UserRepoState.notLogin => SessionStatus.signedOut,
          UserRepoState.checkingToken => SessionStatus.checking,
          UserRepoState.loggedIn => SessionStatus.authenticated,
          UserRepoState.expired => SessionStatus.expired,
        },
        userId: _user?.id ?? int.tryParse(storage.userId ?? ''),
        avatarUrl: _user?.avatarUrl ?? '',
        canUpload: _canUpload,
      ),
    );
  }

  void _updateRefreshTimer() {
    if (_state != UserRepoState.loggedIn) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
      return;
    }
    _refreshTimer ??= Timer.periodic(refreshInterval, (_) {
      unawaited(refreshCurrentUser());
    });
  }
}
