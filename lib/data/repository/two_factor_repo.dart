/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:codegrove/data/api/extensions/two_factor_api.dart';
import 'package:codegrove/data/api/flarum_transport_error.dart';
import 'package:codegrove/data/model/two_factor.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:dio/dio.dart' show CancelToken;

/// 两步验证仓库（ianm-twofactor）。
///
/// 所有接口都是写操作或与当前用户强绑定的读取，不做缓存；
/// 启用 / 停用后由调用方刷新当前用户资料以同步状态。
class TwoFactorRepository {
  TwoFactorRepository(this.api);

  final TwoFactorApi api;

  /// 读取二维码与手动密钥（服务端会在此生成并保存 secret）。
  Future<RepoResult<TwoFactorSetup>> getSetup(
    int userId, {
    CancelToken? cancelToken,
  }) async {
    try {
      final setup = await api.fetchSetup(userId, cancelToken: cancelToken);
      return RepoResult.fromNullable(setup);
    } on FlarumTransportError catch (error, stackTrace) {
      LogUtil.errorE('[TwoFactorRepository] fetch setup failed', error, stackTrace);
      return RepoResult.failure(
        RepoError.fromTransport(error, extensionEndpoint: true),
      );
    } catch (error, stackTrace) {
      LogUtil.errorE('[TwoFactorRepository] fetch setup failed', error, stackTrace);
      return RepoResult.failure(RepoError.unknown(error, stackTrace));
    }
  }

  /// 校验动态码并启用两步验证；成功时携带一次性恢复码。
  Future<RepoResult<TwoFactorVerifyResult>> verify(String token) async {
    try {
      final result = await api.verify(token);
      if (!result.success) {
        return const RepoResult.failure(RepoError.operationFailed);
      }
      return RepoResult.success(result);
    } on FlarumTransportError catch (error, stackTrace) {
      LogUtil.errorE('[TwoFactorRepository] verify failed', error, stackTrace);
      return RepoResult.failure(
        RepoError.fromTransport(error, extensionEndpoint: true),
      );
    } catch (error, stackTrace) {
      LogUtil.errorE('[TwoFactorRepository] verify failed', error, stackTrace);
      return RepoResult.failure(RepoError.unknown(error, stackTrace));
    }
  }

  /// 停用两步验证。
  Future<RepoResult<void>> disable(int userId) async {
    try {
      final ok = await api.disable(userId);
      return ok
          ? const RepoResult.success(null)
          : const RepoResult.failure(RepoError.operationFailed);
    } on FlarumTransportError catch (error, stackTrace) {
      LogUtil.errorE('[TwoFactorRepository] disable failed', error, stackTrace);
      return RepoResult.failure(
        RepoError.fromTransport(error, extensionEndpoint: true),
      );
    } catch (error, stackTrace) {
      LogUtil.errorE('[TwoFactorRepository] disable failed', error, stackTrace);
      return RepoResult.failure(RepoError.unknown(error, stackTrace));
    }
  }

  /// 把服务端错误翻译为页面可直接展示的提示类型。
  ///
  /// 422 的 `token` 字段错误 → [TwoFactorErrorKind.invalidToken]；
  /// 403 → [TwoFactorErrorKind.forbidden]；404 → 扩展未安装或未启用。
  static TwoFactorErrorKind classifyError(RepoError? error) {
    if (error == null) return TwoFactorErrorKind.none;
    switch (error.type) {
      case RepoErrorType.validation:
        return error.validationErrors.containsKey('token') ||
                error.sourcePointer?.endsWith('/token') == true
            ? TwoFactorErrorKind.invalidToken
            : TwoFactorErrorKind.unknown;
      case RepoErrorType.forbidden:
      case RepoErrorType.tokenExpired:
        return TwoFactorErrorKind.forbidden;
      case RepoErrorType.notFound:
      case RepoErrorType.extensionUnavailable:
        return TwoFactorErrorKind.unavailable;
      case RepoErrorType.network:
      case RepoErrorType.timeout:
        return TwoFactorErrorKind.network;
      default:
        return TwoFactorErrorKind.unknown;
    }
  }
}

/// 两步验证操作的失败类别，供页面选择提示文案。
enum TwoFactorErrorKind {
  none,
  invalidToken,
  forbidden,
  unavailable,
  network,
  unknown,
}
