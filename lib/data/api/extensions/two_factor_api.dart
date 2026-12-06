/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:codegrove/data/api/flarum_api_client.dart';
import 'package:codegrove/data/json/json_reader.dart';
import 'package:codegrove/data/model/two_factor.dart';
import 'package:dio/dio.dart' show CancelToken, FormData, Headers, Options;

/// ianm-twofactor 扩展的 API 客户端。
///
/// 协议（v2.x，Flarum 2）：
/// - `GET /api/users/{id}/twofactor/qrcode` → `{ svg, code }`
///   `svg` 为 `data:image/svg+xml;base64,...`，`code` 为 Base32 密钥。
///   仅本人可访问；若用户尚无 secret，服务端会在此处生成并保存。
/// - `POST /api/users/twofactor/verify`，表单字段 `token`
///   → `{ success: true, backupCodes: [...] }`。首次验证通过即视为启用，
///   并一次性返回恢复码；之后不会再展示。
/// - `DELETE /api/users/{id}/twofactor/disable` → 204。
/// - `POST /api/token` 多一个 `twoFactorToken` 字段：账号开启 2FA 但未携带
///   时返回 422，`errors[0].detail` 为 `two_factor_required`；验证码错误时为
///   `two_factor_incorrect`。
class TwoFactorApi {
  TwoFactorApi(this.client);

  final FlarumApiClient client;

  static const String _base = '/api/users/twofactor';

  /// 登录接口在缺少 / 错误 2FA 令牌时返回的 `detail` 文本。
  static const String loginTokenRequired = 'two_factor_required';
  static const String loginTokenIncorrect = 'two_factor_incorrect';

  // ─────────────────────────── 读取 ───────────────────────────

  /// 读取当前用户的二维码与手动密钥。
  ///
  /// 服务端会在 secret 为空时生成一个新的并保存，因此这个接口是
  /// 「开始启用」的入口，而不是纯读取。
  Future<TwoFactorSetup?> fetchSetup(
    int userId, {
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      '/api/users/$userId/twofactor/qrcode',
      cancelToken: cancelToken,
    );
    return parseSetup(response.data);
  }

  // ─────────────────────────── 写操作 ───────────────────────────

  /// 用验证器 App 中的 6 位动态码校验并启用两步验证。
  ///
  /// 成功时返回一次性恢复码列表；失败时抛出 [FlarumTransportError]，
  /// `validationErrors['token']` 为服务端提示（如 "The token is invalid."）。
  Future<TwoFactorVerifyResult> verify(String token) async {
    final response = await client.post<Object?>(
      '$_base/verify',
      data: {'token': token.trim()},
      options: Options(contentType: Headers.formUrlEncodedContentType),
    );
    return parseVerifyResult(response.data);
  }

  /// 停用当前用户的两步验证。
  ///
  /// 服务端在无权限时返回 403，未启用时返回 404。
  Future<bool> disable(int userId) async {
    final response = await client.delete<Object?>(
      '/api/users/$userId/twofactor/disable',
    );
    final code = response.statusCode ?? 0;
    return code == 200 || code == 204;
  }

  // ─────────────────────────── 解析 ───────────────────────────

  static TwoFactorSetup? parseSetup(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    final svg = json.string('svg').trim();
    final code = json.string('code').trim();
    if (svg.isEmpty && code.isEmpty) return null;
    return TwoFactorSetup(svgDataUri: svg, secret: code);
  }

  static TwoFactorVerifyResult parseVerifyResult(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    final success = json.boolean('success', true);
    final codes = <String>[
      for (final item in json.list('backupCodes'))
        if (item != null && item.toString().trim().isNotEmpty)
          item.toString().trim(),
    ];
    return TwoFactorVerifyResult(success: success, backupCodes: codes);
  }

  /// 从登录接口的 422 响应中识别 2FA 相关错误。
  ///
  /// 服务端（`CreateTwoFactorTokenController`）抛出的 `ValidationException`
  /// 形如 `{"errors":[{"detail":"two_factor_required",
  /// "source":{"pointer":"/data/attributes/twoFactorToken"}}]}`。
  /// 这里同时匹配 `detail` 文本与 `source.pointer`，以兼容不同版本。
  /// 返回 null 表示这不是 2FA 错误（例如账号密码错误）。
  static LoginTwoFactorFailure? parseLoginFailure(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    for (final item in json.list('errors')) {
      final error = JsonReader(asJsonMap(item));
      final detail = error.string('detail').trim().toLowerCase();
      final code = error.string('code').trim().toLowerCase();
      final source = JsonReader(error.map('source'));
      final pointer = source.string('pointer').trim().toLowerCase();
      final isTokenField =
          pointer.endsWith('/twofactortoken') ||
          detail.startsWith('two_factor_') ||
          code.startsWith('two_factor_');
      if (!isTokenField) continue;
      final marker = detail.isNotEmpty ? detail : code;
      if (marker == loginTokenRequired) return LoginTwoFactorFailure.required;
      if (marker == loginTokenIncorrect) {
        return LoginTwoFactorFailure.incorrect;
      }
    }
    return null;
  }

  /// 构造登录表单。2FA 令牌为空时不发送该字段，
  /// 以便服务端按「未开启 2FA」的普通流程处理。
  static FormData loginForm({
    required String identification,
    required String password,
    required bool remember,
    String? twoFactorToken,
  }) {
    final code = twoFactorToken?.trim() ?? '';
    return FormData.fromMap({
      'identification': identification,
      'password': password,
      'remember': remember ? 1 : 0,
      if (code.isNotEmpty) 'twoFactorToken': code,
    });
  }
}
