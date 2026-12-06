import 'package:dio/dio.dart';
import 'package:codegrove/data/api/extensions/two_factor_api.dart';
import 'package:codegrove/data/api/flarum_api_client.dart';
import 'package:codegrove/data/api/flarum_auth.dart';
import 'package:codegrove/data/api/flarum_transport_error.dart';
import 'package:codegrove/data/api/mappers/auth_mapper.dart';
import 'package:codegrove/data/model/login_result.dart';
import 'package:codegrove/data/model/two_factor.dart';

class AuthApi {
  AuthApi(this.client);

  final FlarumApiClient client;

  /// 登录（`POST /api/token`）。
  ///
  /// [twoFactorToken] 为 ianm-twofactor 的动态码或恢复码；为空时不发送。
  /// 账号已开启 2FA 但未携带 / 携带错误令牌时，抛出 [TwoFactorLoginException]，
  /// 调用方据此弹出令牌输入框并重试；其余失败返回 null。
  Future<LoginResult?> login({
    required String identification,
    required String password,
    bool remember = true,
    String? twoFactorToken,
  }) async {
    try {
      final response = await client.post<Object?>(
        '/api/token',
        data: TwoFactorApi.loginForm(
          identification: identification,
          password: password,
          remember: remember,
          twoFactorToken: twoFactorToken,
        ),
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      return const AuthMapper().loginResult(response.data);
    } on FlarumTransportError catch (error) {
      final failure = error.statusCode == 422
          ? TwoFactorApi.parseLoginFailure(error.responseData)
          : null;
      if (failure != null) throw TwoFactorLoginException(failure);
      rethrow;
    }
  }

  /// 注册新用户（`POST /api/users`，JSON:API）。
  ///
  /// [nickname] 仅在 flarum-nicknames 开启「注册时设置昵称」时传入；
  /// [turnstileToken] 仅在 flectar-turnstile 开启注册验证时传入
  /// （扩展在 `UserResource` 上声明了 `turnstileToken` 可写属性）。
  ///
  /// linkrobins-referral 的邀请码**不走请求体**，而是由
  /// `CaptureReferralCookieMiddleware` 从 `referral_code` cookie 读取，
  /// 因此调用方需通过 [inviteCode] 让本方法以 `Cookie` 请求头发送。
  /// 服务端 422 校验错误以 `inviteCode` 为字段名返回。
  Future<void> register({
    required String username,
    required String email,
    required String password,
    String? nickname,
    String? inviteCode,
    String? turnstileToken,
  }) async {
    final attributes = <String, dynamic>{
      'username': username,
      'email': email,
      'password': password,
      if (nickname != null && nickname.isNotEmpty) 'nickname': nickname,
      if (turnstileToken != null && turnstileToken.isNotEmpty)
        'turnstileToken': turnstileToken,
    };
    final code = inviteCode?.trim() ?? '';
    await client.post<Object?>(
      '/api/users',
      data: {
        'data': {'type': 'users', 'attributes': attributes},
      },
      options: Options(
        headers: {
          if (code.isNotEmpty) 'Cookie': 'referral_code=${Uri.encodeComponent(code)}',
        },
      ),
    );
  }

  /// 请求重置密码邮件（`POST /api/forgot`）。
  ///
  /// Flarum 无论邮箱是否存在都返回 200（避免枚举用户），
  /// 因此调用方只需区分「请求成功」与「网络 / 校验错误」。
  /// [turnstileToken] 在 flectar-turnstile 开启忘记密码验证时必填。
  Future<void> forgotPassword({
    required String email,
    String? turnstileToken,
  }) async {
    await client.post<Object?>(
      '/api/forgot',
      data: {
        'email': email,
        if (turnstileToken != null && turnstileToken.isNotEmpty)
          'turnstileToken': turnstileToken,
      },
      options: Options(contentType: Headers.jsonContentType),
    );
  }

  Future<bool> logout({bool global = false}) async {
    if (client.auth.kind != FlarumAuthKind.accessToken) return true;
    try {
      final response = await client.post<Object?>(
        '/logout',
        data: {if (global) 'global': 1},
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } on FlarumTransportError catch (error) {
      if (error.statusCode == 404 || error.statusCode == 405) {
        client.setEnvironment(
          client.environment.copyWith(
            features: client.environment.features.copyWith(
              supportsPostLogout: false,
            ),
          ),
        );
        return true;
      }
      return false;
    }
  }
}
