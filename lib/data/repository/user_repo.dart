import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:codegrove/data/model/badge.dart';
import 'package:codegrove/data/model/group_info.dart';
import 'package:codegrove/data/model/two_factor.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/repository/two_factor_repo.dart';
import 'package:codegrove/data/repository/user/session_repository.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:codegrove/data/repository/user/user_directory_repository.dart';
import 'package:codegrove/data/repository/user/user_profile_mutation_service.dart';
import 'package:codegrove/data/repository/user/user_repository.dart';

export 'user/session_repository.dart' show UserRepoState, LoginFailure, LoginOutcome;
export 'user/user_directory_repository.dart' show UserDirectorySort;

class UserRepo {
  UserRepo(
    this.sessionRepository,
    this.userRepository,
    this.directoryRepository,
    this.profileMutationService,
    this.twoFactorRepository,
  );

  final SessionRepository sessionRepository;
  final UserRepository userRepository;
  final UserDirectoryRepository directoryRepository;
  final UserProfileMutationService profileMutationService;
  final TwoFactorRepository twoFactorRepository;

  UserRepoState get state => sessionRepository.state;
  bool get isLogin => sessionRepository.isLogin;
  UserInfo? get user => sessionRepository.user;
  int get userId => sessionRepository.userId;

  Future<RepoResult<UserInfo>> getUserInfoByNameOrId(
    String idOrName, {
    CancelToken? cancelToken,
  }) {
    return userRepository.getByNameOrId(idOrName, cancelToken: cancelToken);
  }

  Future<UserInfo?> getCachedUserInfoByNameOrId(String idOrName) {
    return userRepository.getCachedByNameOrId(idOrName);
  }

  Future<PagedRepoResult<UserInfo>> getUserDirectory({
    int limit = 100,
    int offset = 0,
    UserDirectorySort sort = UserDirectorySort.unknown,
    int? groupId,
    CancelToken? cancelToken,
  }) {
    return directoryRepository.getDirectory(
      limit: limit,
      offset: offset,
      sort: sort,
      groupId: groupId,
      cancelToken: cancelToken,
    );
  }

  Future<List<UserInfo>> getCachedUserDirectory({
    int limit = 100,
    int offset = 0,
    UserDirectorySort sort = UserDirectorySort.unknown,
    int? groupId,
  }) {
    return directoryRepository.getCachedDirectory(
      limit: limit,
      offset: offset,
      sort: sort,
      groupId: groupId,
    );
  }

  Future<RepoResult<List<GroupInfo>>> getUserGroups({
    CancelToken? cancelToken,
    bool force = false,
  }) {
    return directoryRepository.getGroups(
      cancelToken: cancelToken,
      force: force,
    );
  }

  Future<RepoResult<void>> uploadAvatar({
    required int userId,
    required Uint8List fileData,
    required String fileName,
  }) {
    return profileMutationService.uploadAvatar(
      userId: userId,
      fileData: fileData,
      fileName: fileName,
    );
  }

  Future<RepoResult<void>> updateBio(int userId, String bio) {
    return profileMutationService.updateBio(userId, bio);
  }

  Future<RepoResult<void>> updateNickname({
    required int userId,
    required String username,
    required String nickname,
  }) {
    return profileMutationService.updateNickname(
      userId: userId,
      username: username,
      nickname: nickname,
    );
  }

  /// 申请认证（ramon-verified）。
  ///
  /// [reason] 为申请理由（选填，≤1000 字）；[documentType] / [documentPath]
  /// 为证件信息，站长开启「必须上传证件」时必填。
  Future<RepoResult<void>> requestVerification({
    String reason = '',
    String documentType = '',
    String documentPath = '',
  }) {
    return profileMutationService.requestVerification(
      userId,
      reason: reason,
      documentType: documentType,
      documentPath: documentPath,
    );
  }

  /// 上传认证证件，成功时返回服务端分配的 `documentPath`。
  Future<RepoResult<String>> uploadVerificationDocument({
    required Uint8List fileData,
    required String fileName,
  }) {
    return profileMutationService.uploadVerificationDocument(
      fileData: fileData,
      fileName: fileName,
    );
  }

  /// 设置邮件摘要频率（ernestdefoe-digest-mail）；空串表示关闭。
  Future<RepoResult<void>> updateDigestFrequency(int userId, String frequency) {
    return profileMutationService.updateDigestFrequency(userId, frequency);
  }

  /// 修改邮箱（Flarum 核心）。新地址需通过确认邮件激活后才生效。
  Future<RepoResult<void>> updateEmail(int userId, String email) {
    return profileMutationService.updateEmail(userId, email);
  }

  // ─────────────────────────── 两步验证（ianm-twofactor） ───────────────────────────

  /// 读取二维码与手动密钥（服务端会在此生成并保存 secret）。
  Future<RepoResult<TwoFactorSetup>> getTwoFactorSetup(
    int userId, {
    CancelToken? cancelToken,
  }) {
    return twoFactorRepository.getSetup(userId, cancelToken: cancelToken);
  }

  /// 校验动态码并启用两步验证；成功时携带一次性恢复码。
  Future<RepoResult<TwoFactorVerifyResult>> verifyTwoFactor(String token) {
    return twoFactorRepository.verify(token);
  }

  /// 停用两步验证。
  Future<RepoResult<void>> disableTwoFactor(int userId) {
    return twoFactorRepository.disable(userId);
  }

  Future<RepoResult<List<UserBadge>>> getUserBadges(
    int userId, {
    CancelToken? cancelToken,
  }) {
    return userRepository.getBadges(userId, cancelToken: cancelToken);
  }

  Future<void> setup() => sessionRepository.setup();

  /// 注册新账号（成功后自动登录）。字段级错误见 `error.validationErrors`。
  Future<RepoResult<void>> register({
    required String username,
    required String email,
    required String password,
    String? nickname,
    String? inviteCode,
    String? turnstileToken,
  }) {
    return sessionRepository.register(
      username: username,
      email: email,
      password: password,
      nickname: nickname,
      inviteCode: inviteCode,
      turnstileToken: turnstileToken,
    );
  }

  /// 请求重置密码邮件。
  Future<RepoResult<void>> requestPasswordReset({
    required String email,
    String? turnstileToken,
  }) {
    return sessionRepository.requestPasswordReset(
      email: email,
      turnstileToken: turnstileToken,
    );
  }

  Future<bool> login(
    String username,
    String password, {
    bool autoRelogin = true,
  }) {
    return sessionRepository.login(
      username,
      password,
      autoRelogin: autoRelogin,
    );
  }

  /// 登录并返回结构化结果，用于区分「账号密码错误」与「需要两步验证令牌」。
  ///
  /// 账号开启了两步验证时，首次调用（不带令牌）返回
  /// [LoginFailure.twoFactorRequired]；携带错误令牌返回
  /// [LoginFailure.twoFactorIncorrect]。调用方应弹出令牌输入框后
  /// 携带 [twoFactorToken] 重试。
  Future<LoginOutcome> loginWithTwoFactor(
    String username,
    String password, {
    String? twoFactorToken,
    bool remember = true,
  }) {
    return sessionRepository.loginWithTwoFactor(
      username,
      password,
      twoFactorToken: twoFactorToken,
      remember: remember,
    );
  }

  Future<bool> refreshCurrentUser() {
    return sessionRepository.refreshCurrentUser();
  }

  Future<void> logout() => sessionRepository.logout();

  Future<void> refreshForumPermissions() {
    return sessionRepository.refreshPermissions();
  }
}
