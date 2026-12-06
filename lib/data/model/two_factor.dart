/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'dart:convert';

import 'package:flutter/foundation.dart';

/// 两步验证的初始化数据（`GET /api/users/{id}/twofactor/qrcode`）。
@immutable
class TwoFactorSetup {
  const TwoFactorSetup({required this.svgDataUri, required this.secret});

  /// 二维码的 SVG data URI（`data:image/svg+xml;base64,...`）。
  final String svgDataUri;

  /// Base32 密钥，供用户手动添加到验证器 App。
  final String secret;

  /// 是否带有可渲染的二维码。
  bool get hasQrCode => svgDataUri.trim().isNotEmpty;

  /// 是否带有手动密钥。
  bool get hasSecret => secret.trim().isNotEmpty;

  /// 解码后的 SVG 文本；不是合法的 base64 data URI 时返回 null。
  String? get svgText => decodeSvgDataUri(svgDataUri);

  /// 把密钥按 4 位一组格式化，便于人工抄录。
  String get formattedSecret => formatSecret(secret);

  static String formatSecret(String raw) {
    final compact = raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (compact.isEmpty) return '';
    final buffer = StringBuffer();
    for (var i = 0; i < compact.length; i += 4) {
      final end = (i + 4) > compact.length ? compact.length : i + 4;
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(compact.substring(i, end));
    }
    return buffer.toString();
  }

  /// 解码 `data:image/svg+xml[;base64],...` 形式的 data URI。
  ///
  /// 服务端（`ShowQrCodeController`）始终使用 base64 编码，
  /// 但这里也兼容未编码的 percent-encoding 形式，以防扩展版本差异。
  static String? decodeSvgDataUri(String uri) {
    final value = uri.trim();
    if (value.isEmpty) return null;
    if (!value.toLowerCase().startsWith('data:')) {
      // 不是 data URI：可能直接就是 SVG 文本。
      return value.contains('<svg') ? value : null;
    }
    final comma = value.indexOf(',');
    if (comma < 0) return null;
    final header = value.substring(0, comma).toLowerCase();
    final payload = value.substring(comma + 1);
    try {
      if (header.contains(';base64')) {
        return utf8.decode(base64Decode(payload));
      }
      return Uri.decodeComponent(payload);
    } catch (_) {
      return null;
    }
  }
}

/// 校验并启用两步验证后的结果（`POST /api/users/twofactor/verify`）。
@immutable
class TwoFactorVerifyResult {
  const TwoFactorVerifyResult({required this.success, required this.backupCodes});

  final bool success;

  /// 一次性恢复码（6 位数字）。仅在首次启用时返回，之后不会再展示。
  final List<String> backupCodes;

  bool get hasBackupCodes => backupCodes.isNotEmpty;
}

/// 登录接口返回的 2FA 相关失败类型。
enum LoginTwoFactorFailure {
  /// 账号已开启 2FA，但请求未携带令牌。
  required,

  /// 携带的令牌（动态码或恢复码）不正确。
  incorrect,
}

/// 登录时需要（或输错）两步验证令牌。
///
/// 由 [AuthApi.login] 抛出，调用方应弹出令牌输入框，
/// 携带用户输入的令牌重新调用登录。
class TwoFactorLoginException implements Exception {
  const TwoFactorLoginException(this.failure);

  final LoginTwoFactorFailure failure;

  bool get isRequired => failure == LoginTwoFactorFailure.required;
  bool get isIncorrect => failure == LoginTwoFactorFailure.incorrect;

  @override
  String toString() => 'TwoFactorLoginException(${failure.name})';
}
