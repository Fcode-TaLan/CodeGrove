/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:codegrove/data/api/extensions/point_system_api.dart';
import 'package:codegrove/data/api/flarum_transport_error.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:dio/dio.dart' show CancelToken;

/// 积分系统仓库。
///
/// 目录与余额分两次请求（分别来自论坛资源和用户资源），这里负责把它们
/// 聚合成页面需要的快照，并把后端的业务错误码翻译成 UI 可读的枚举。
class PointSystemRepository {
  PointSystemRepository(this.api);

  final PointSystemApi api;

  PointShopCatalog? _catalogCache;
  DateTime? _catalogCachedAt;
  PointBalance? _balanceCache;
  int? _balanceCachedForUser;

  /// 目录缓存有效期。目录按 actor 计算（`isAvailable` 等），登录态切换时
  /// 由 [invalidate] 主动清空，这里的时间窗只是兜底。
  static const Duration catalogTtl = Duration(minutes: 5);

  /// 读取商店目录（带缓存）。
  Future<RepoResult<PointShopCatalog>> getCatalog({
    bool force = false,
    CancelToken? cancelToken,
  }) async {
    final cached = _catalogCache;
    final cachedAt = _catalogCachedAt;
    if (!force &&
        cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < catalogTtl) {
      return RepoResult.success(cached, fromCache: true);
    }
    try {
      final catalog = await api.fetchCatalog(cancelToken: cancelToken);
      if (catalog == null) return const RepoResult.failure(RepoError.empty);
      _catalogCache = catalog;
      _catalogCachedAt = DateTime.now();
      return RepoResult.success(catalog);
    } on FlarumTransportError catch (error) {
      return RepoResult.failure(
        RepoError.fromTransport(error, extensionEndpoint: true),
      );
    } catch (e, s) {
      return RepoResult.failure(RepoError.unknown(e, s));
    }
  }

  /// 读取用户积分概览（带缓存，切换用户时自动失效）。
  Future<RepoResult<PointBalance>> getBalance(
    int userId, {
    bool force = false,
    CancelToken? cancelToken,
  }) async {
    final cached = _balanceCache;
    if (!force && cached != null && _balanceCachedForUser == userId) {
      return RepoResult.success(cached, fromCache: true);
    }
    try {
      final balance = await api.fetchBalance(userId, cancelToken: cancelToken);
      if (balance == null) return const RepoResult.failure(RepoError.empty);
      _balanceCache = balance;
      _balanceCachedForUser = userId;
      return RepoResult.success(balance);
    } on FlarumTransportError catch (error) {
      return RepoResult.failure(
        RepoError.fromTransport(error, extensionEndpoint: true),
      );
    } catch (e, s) {
      return RepoResult.failure(RepoError.unknown(e, s));
    }
  }

  /// 一次性读取页面所需的全部数据。
  ///
  /// 目录与余额并行请求；任一失败不影响另一个（目录失败时仍可展示余额）。
  Future<RepoResult<PointSystemSnapshot>> getSnapshot({
    required int userId,
    bool force = false,
    CancelToken? cancelToken,
  }) async {
    final results = await Future.wait([
      getCatalog(force: force, cancelToken: cancelToken),
      getBalance(userId, force: force, cancelToken: cancelToken),
    ]);
    final catalogResult = results[0] as RepoResult<PointShopCatalog>;
    final balanceResult = results[1] as RepoResult<PointBalance>;

    if (catalogResult.isFailure && balanceResult.isFailure) {
      return RepoResult.failure(catalogResult.error!);
    }
    return RepoResult.success(
      PointSystemSnapshot(
        balance: balanceResult.data ?? PointBalance.empty,
        catalog: catalogResult.data ?? PointShopCatalog.empty,
      ),
    );
  }

  Future<RepoResult<PointTradeList>> getTrades({
    CancelToken? cancelToken,
  }) async {
    try {
      final trades = await api.fetchTrades(cancelToken: cancelToken);
      return RepoResult.fromNullable(trades);
    } on FlarumTransportError catch (error) {
      return RepoResult.failure(
        RepoError.fromTransport(error, extensionEndpoint: true),
      );
    } catch (e, s) {
      return RepoResult.failure(RepoError.unknown(e, s));
    }
  }

  // ─────────────────────────── 购买 / 装备 ───────────────────────────

  Future<RepoResult<bool>> claimItem({
    required String type,
    required int id,
    CancelToken? cancelToken,
  }) async {
    try {
      final isNew = await api.claimItem(
        type: type,
        id: id,
        cancelToken: cancelToken,
      );
      _balanceCache = null;
      return RepoResult.success(isNew);
    } on FlarumTransportError catch (error) {
      return RepoResult.failure(_mapClaimError(error));
    } catch (e, s) {
      return RepoResult.failure(RepoError.unknown(e, s));
    }
  }

  Future<RepoResult<bool>> claimTier({
    required int offerId,
    String? mode,
    CancelToken? cancelToken,
  }) async {
    try {
      await api.claimTier(
        offerId: offerId,
        mode: mode,
        cancelToken: cancelToken,
      );
      _balanceCache = null;
      return const RepoResult.success(true);
    } on FlarumTransportError catch (error) {
      return RepoResult.failure(_mapClaimError(error));
    } catch (e, s) {
      return RepoResult.failure(RepoError.unknown(e, s));
    }
  }

  Future<RepoResult<bool>> equip({
    required String type,
    required int id,
    CancelToken? cancelToken,
  }) async {
    try {
      await api.equip(type: type, id: id, cancelToken: cancelToken);
      _patchEquipped(type, id);
      return const RepoResult.success(true);
    } on FlarumTransportError catch (error) {
      return RepoResult.failure(_mapClaimError(error));
    } catch (e, s) {
      return RepoResult.failure(RepoError.unknown(e, s));
    }
  }

  Future<RepoResult<bool>> unequip({
    required String type,
    CancelToken? cancelToken,
  }) async {
    try {
      await api.unequip(type: type, cancelToken: cancelToken);
      _patchEquipped(type, null);
      return const RepoResult.success(true);
    } on FlarumTransportError catch (error) {
      return RepoResult.failure(_mapClaimError(error));
    } catch (e, s) {
      return RepoResult.failure(RepoError.unknown(e, s));
    }
  }

  // ─────────────────────────── 交易 ───────────────────────────

  Future<RepoResult<PointTrade>> openTrade({
    required int recipientId,
    CancelToken? cancelToken,
  }) => _tradeCall(
    () => api.openTrade(recipientId: recipientId, cancelToken: cancelToken),
  );

  Future<RepoResult<PointTrade>> getTrade(
    int id, {
    CancelToken? cancelToken,
  }) => _tradeCall(() => api.fetchTrade(id, cancelToken: cancelToken));

  Future<RepoResult<PointTrade>> updateTradeOffer({
    required int tradeId,
    required int points,
    required List<({String type, int id})> items,
    CancelToken? cancelToken,
  }) => _tradeCall(
    () => api.updateTradeOffer(
      tradeId: tradeId,
      points: points,
      items: items,
      cancelToken: cancelToken,
    ),
  );

  Future<RepoResult<PointTrade>> acceptTrade(
    int id, {
    CancelToken? cancelToken,
  }) => _tradeCall(() => api.acceptTrade(id, cancelToken: cancelToken));

  Future<RepoResult<PointTrade>> finalizeTrade(
    int id, {
    CancelToken? cancelToken,
  }) async {
    final result = await _tradeCall(
      () => api.finalizeTrade(id, cancelToken: cancelToken),
    );
    if (result.isSuccess) _balanceCache = null;
    return result;
  }

  Future<RepoResult<PointTrade>> cancelTrade(
    int id, {
    CancelToken? cancelToken,
  }) => _tradeCall(() => api.cancelTrade(id, cancelToken: cancelToken));

  Future<RepoResult<PointTrade>> _tradeCall(
    Future<PointTrade?> Function() call,
  ) async {
    try {
      return RepoResult.fromNullable(await call());
    } on FlarumTransportError catch (error) {
      return RepoResult.failure(_mapClaimError(error));
    } catch (e, s) {
      return RepoResult.failure(RepoError.unknown(e, s));
    }
  }

  // ─────────────────────────── 缓存管理 ───────────────────────────

  /// 登录态变化 / 切换站点时清空全部缓存。
  void invalidate() {
    _catalogCache = null;
    _catalogCachedAt = null;
    _balanceCache = null;
    _balanceCachedForUser = null;
  }

  /// 购买成功后本地同步余额缓存，避免立刻重拉。
  void applyLocalBalance(int balance) {
    final cached = _balanceCache;
    if (cached == null) return;
    _balanceCache = cached.copyWith(balance: balance);
  }

  void _patchEquipped(String type, int? id) {
    final cached = _balanceCache;
    if (cached == null) return;
    final item = id == null ? null : _catalogCache?.findItem(type, id);
    _balanceCache = cached.copyWith(
      equipped: cached.equipped.withEquipped(type, id, item: item),
    );
  }

  /// 把后端业务错误码映射为 [PointClaimError]，供 UI 直接展示。
  ///
  /// 后端 `ClaimItemController` 在 422 响应里返回 `errors[0].code`，
  /// 取值为 `insufficient_balance` / `sold_out` / `expired` /
  /// `group_restricted` / `not_yet_available` / `disabled`，
  /// 或直接是异常消息文本。
  RepoError _mapClaimError(FlarumTransportError error) {
    final mapped = RepoError.fromTransport(error, extensionEndpoint: true);
    final code = mapped.code?.toLowerCase() ?? '';
    final detail = (mapped.detail ?? '').toLowerCase();
    final haystack = '$code $detail';

    String? business;
    if (haystack.contains('insufficient')) {
      business = PointClaimErrorCode.insufficientBalance;
    } else if (haystack.contains('sold_out') || haystack.contains('sold out')) {
      business = PointClaimErrorCode.soldOut;
    } else if (haystack.contains('not_yet_available') ||
        haystack.contains('not yet')) {
      business = PointClaimErrorCode.notYetAvailable;
    } else if (haystack.contains('expired')) {
      business = PointClaimErrorCode.expired;
    } else if (haystack.contains('group_restricted') ||
        haystack.contains('restricted')) {
      business = PointClaimErrorCode.groupRestricted;
    } else if (haystack.contains('disabled')) {
      business = PointClaimErrorCode.disabled;
    } else if (haystack.contains('item_equipped') ||
        haystack.contains('equipped')) {
      business = PointClaimErrorCode.itemEquipped;
    } else if (haystack.contains('not_owned') ||
        haystack.contains('not owned')) {
      business = PointClaimErrorCode.notOwned;
    } else if (haystack.contains('cannot_trade_with_self') ||
        haystack.contains('yourself')) {
      business = PointClaimErrorCode.cannotTradeWithSelf;
    } else if (haystack.contains('user_not_found')) {
      business = PointClaimErrorCode.userNotFound;
    } else if (haystack.contains('duplicate_with_other_side')) {
      business = PointClaimErrorCode.duplicateItem;
    } else if (haystack.contains('too_many')) {
      business = PointClaimErrorCode.tooManyItems;
    } else if (haystack.contains('pending_trade') ||
        haystack.contains('already')) {
      business = PointClaimErrorCode.tradeExists;
    }

    if (business == null) return mapped;
    return RepoError(
      type: RepoErrorType.validation,
      message: mapped.message,
      cause: mapped.cause,
      stackTrace: mapped.stackTrace,
      statusCode: mapped.statusCode,
      code: business,
      detail: mapped.detail,
      sourcePointer: mapped.sourcePointer,
      validationErrors: mapped.validationErrors,
    );
  }
}

/// 积分系统的业务错误码（由 [PointSystemRepository._mapClaimError] 归一化）。
abstract final class PointClaimErrorCode {
  static const String insufficientBalance = 'insufficient_balance';
  static const String soldOut = 'sold_out';
  static const String expired = 'expired';
  static const String notYetAvailable = 'not_yet_available';
  static const String groupRestricted = 'group_restricted';
  static const String disabled = 'disabled';
  static const String itemEquipped = 'item_equipped';
  static const String notOwned = 'not_owned';
  static const String cannotTradeWithSelf = 'cannot_trade_with_self';
  static const String userNotFound = 'user_not_found';
  static const String duplicateItem = 'duplicate_with_other_side';
  static const String tooManyItems = 'too_many';
  static const String tradeExists = 'trade_exists';
}
