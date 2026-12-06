/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'dart:async';

import 'package:get/get.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/data/repository/point_system_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/session/session_state.dart';
import 'package:codegrove/di/injector.dart';

/// 积分页面的子标签。
enum PointsTab { overview, shop, owned, trades }

class PointsController extends GetxController {
  static const String tag = 'home_points';

  final PointSystemRepository _repo = getIt<PointSystemRepository>();
  final SessionState _session = getIt<SessionState>();

  // ─────────────────────────── 状态 ───────────────────────────

  final Rx<PointsTab> currentTab = PointsTab.overview.obs;
  final RxBool isLoading = false.obs;
  final RxBool hasLoaded = false.obs;
  final RxBool isBusy = false.obs;
  final Rxn<RepoError> error = Rxn<RepoError>();

  final Rxn<PointBalance> balance = Rxn<PointBalance>();
  final Rx<PointShopCatalog> catalog = PointShopCatalog.empty.obs;
  final RxList<PointTrade> openTrades = <PointTrade>[].obs;
  final RxList<PointTrade> tradeHistory = <PointTrade>[].obs;

  /// 商店当前选中的分区（物品类型，或 [PointsSection.groupOffer]）。
  final RxString shopType = PointItemType.avatar.obs;

  /// 「我的物品」当前选中的物品类型。
  final RxString ownedType = PointItemType.avatar.obs;

  /// 正在处理中的物品 / 交易（用于按钮 loading 态）。
  final RxSet<String> pendingKeys = <String>{}.obs;

  /// 交易功能是否可用（登录 + 开关 + 权限）。
  bool get tradeAvailable =>
      isLoggedIn && catalog.value.flags.tradeAvailable;

  bool get isLoggedIn => _session.current.isAuthenticated;

  int? get myUserId => _session.current.userId;

  String get myAvatarUrl => _session.current.avatarUrl;

  PointSystemFlags get flags => catalog.value.flags;

  PointEarningRules get earningRules => catalog.value.earningRules;

  /// 当前用户拥有的物品（按类型分组）。
  List<OwnedPointItem> ownedItemsFor(String type) {
    final b = balance.value;
    if (b == null) return const [];
    final result = <OwnedPointItem>[];
    for (final item in catalog.value.itemsFor(type)) {
      final qty = b.ownedQuantity(type, item.id);
      final equipped = b.equipped.isEquipped(type, item.id);
      if (qty > 0 || equipped) {
        result.add(
          OwnedPointItem(item: item, quantity: qty, isEquipped: equipped),
        );
      }
    }
    return result;
  }

  int ownedCountFor(String type) {
    final b = balance.value;
    if (b == null) return 0;
    return b.ownedIds(type).length;
  }

  bool owns(String type, int id) => balance.value?.owns(type, id) ?? false;

  bool isEquipped(String type, int id) =>
      balance.value?.equipped.isEquipped(type, id) ?? false;

  bool isPending(String key) => pendingKeys.contains(key);

  // ─────────────────────────── 生命周期 ───────────────────────────

  @override
  void onInit() {
    super.onInit();
    _session.state.addListener(_onSessionChanged);
  }

  @override
  void onClose() {
    _session.state.removeListener(_onSessionChanged);
    super.onClose();
  }

  void _onSessionChanged() {
    _repo.invalidate();
    hasLoaded.value = false;
    balance.value = null;
    openTrades.clear();
    tradeHistory.clear();
    error.value = null;
    if (isLoggedIn) {
      unawaited(load(force: true));
    }
  }

  /// 首次进入页面时调用；已加载过则跳过。
  Future<void> ensureLoaded() async {
    if (hasLoaded.value || isLoading.value) return;
    await load();
  }

  Future<void> load({bool force = false}) async {
    if (isLoading.value) return;
    final userId = myUserId;
    if (userId == null) {
      // 未登录：不请求，交由视图显示登录提示。
      hasLoaded.value = true;
      return;
    }
    isLoading.value = true;
    error.value = null;

    final result = await _repo.getSnapshot(userId: userId, force: force);
    final snapshot = result.data;
    if (result.isSuccess && snapshot != null) {
      balance.value = snapshot.balance;
      catalog.value = snapshot.catalog;
      hasLoaded.value = true;
      _normalizeShopType();
    } else {
      error.value = result.error ?? RepoError.operationFailed;
      hasLoaded.value = true;
    }

    isLoading.value = false;
    if (tradeAvailable) {
      unawaited(loadTrades());
    }
  }

  @override
  Future<void> refresh() async {
    await load(force: true);
  }

  void _normalizeShopType() {
    final types = _availableShopTypes;
    if (types.isEmpty) return;
    if (!types.contains(shopType.value)) shopType.value = types.first;
    if (!types.contains(ownedType.value)) ownedType.value = types.first;
  }

  /// 商城全部分区（含当前售罄 / 未上架的分区）。
  ///
  /// 空分区也要展示（如「头衔」可能暂时卖完），由视图层显示
  /// 「这里空空如也」，而不是把分区整个藏起来。
  List<String> get _availableShopTypes => [
    ...PointItemType.all,
    PointsSection.groupOffer,
  ];

  /// 指定分区当前是否有可购买 / 已拥有的物品。
  bool hasItemsFor(String type) {
    if (type == PointsSection.groupOffer) {
      return catalog.value.groupOffers.isNotEmpty;
    }
    return catalog.value.itemsFor(type).isNotEmpty;
  }

  List<String> get availableShopTypes => _availableShopTypes;

  /// 当前商店分区是否为用户组优惠。
  bool get isGroupOfferSection => shopType.value == PointsSection.groupOffer;

  // ─────────────────────────── 标签切换 ───────────────────────────

  void selectTab(PointsTab tab) {
    if (currentTab.value == tab) return;
    currentTab.value = tab;
    if (tab == PointsTab.trades && tradeAvailable && openTrades.isEmpty) {
      unawaited(loadTrades());
    }
  }

  void selectShopType(String type) => shopType.value = type;

  void selectOwnedType(String type) => ownedType.value = type;

  // ─────────────────────────── 商店：购买 ───────────────────────────

  /// 购买物品。返回 null 表示成功，否则返回错误码（见 [PointClaimErrorCode]）。
  Future<String?> claim(PointShopItem item) async {
    final key = 'claim:${item.type}:${item.id}';
    if (pendingKeys.contains(key)) return null;
    pendingKeys.add(key);
    try {
      final result = await _repo.claimItem(type: item.type, id: item.id);
      if (result.isSuccess) {
        await _reloadBalance();
        return null;
      }
      return _errorCodeOf(result.error!);
    } finally {
      pendingKeys.remove(key);
    }
  }

  /// 购买用户组优惠。返回 null 表示成功，否则返回错误码。
  Future<String?> claimGroupOffer(PointGroupOffer offer) async {
    final key = 'tier:${offer.id}';
    if (pendingKeys.contains(key)) return null;
    pendingKeys.add(key);
    try {
      final result = await _repo.claimTier(offerId: offer.id);
      if (result.isSuccess) {
        await _reloadBalance();
        return null;
      }
      return _errorCodeOf(result.error!);
    } finally {
      pendingKeys.remove(key);
    }
  }

  // ─────────────────────────── 装备 / 卸下 ───────────────────────────

  /// 装备物品。返回 null 表示成功，否则返回错误码。
  Future<String?> equip(PointShopItem item) async {
    final key = 'equip:${item.type}:${item.id}';
    if (pendingKeys.contains(key)) return null;
    pendingKeys.add(key);
    try {
      final result = await _repo.equip(type: item.type, id: item.id);
      if (result.isSuccess) {
        _patchEquipped(item, equipped: true);
        return null;
      }
      return _errorCodeOf(result.error!);
    } finally {
      pendingKeys.remove(key);
    }
  }

  /// 卸下某类装备。返回 null 表示成功，否则返回错误码。
  Future<String?> unequip(String type) async {
    final key = 'unequip:$type';
    if (pendingKeys.contains(key)) return null;
    pendingKeys.add(key);
    try {
      final result = await _repo.unequip(type: type);
      if (result.isSuccess) {
        final b = balance.value;
        if (b != null) {
          balance.value = b.copyWith(
            equipped: b.equipped.withUnequipped(type),
          );
        }
        return null;
      }
      return _errorCodeOf(result.error!);
    } finally {
      pendingKeys.remove(key);
    }
  }

  void _patchEquipped(PointShopItem item, {required bool equipped}) {
    final b = balance.value;
    if (b == null) return;
    balance.value = b.copyWith(
      equipped: equipped
          ? b.equipped.withEquipped(item.type, item.id, item: item)
          : b.equipped.withUnequipped(item.type),
    );
  }

  Future<void> _reloadBalance() async {
    final userId = myUserId;
    if (userId == null) return;
    final result = await _repo.getBalance(userId, force: true);
    final b = result.data;
    if (result.isSuccess && b != null) balance.value = b;
  }

  // ─────────────────────────── 交易 ───────────────────────────

  /// 交易列表加载中的标记键（供用户主页「交易」分区显示加载态）。
  static const String tradesLoadingKey = 'trades:load';

  Future<void> loadTrades() async {
    if (pendingKeys.contains(tradesLoadingKey)) return;
    pendingKeys.add(tradesLoadingKey);
    try {
      final result = await _repo.getTrades();
      final list = result.data;
      if (result.isSuccess && list != null) {
        openTrades.assignAll(list.open);
        tradeHistory.assignAll(list.history);
      } else if (openTrades.isEmpty && tradeHistory.isEmpty) {
        error.value = result.error ?? RepoError.operationFailed;
      }
    } finally {
      pendingKeys.remove(tradesLoadingKey);
    }
  }

  /// 发起交易。返回 (tradeId, errorCode) 二选一。
  Future<({int? tradeId, String? error})> openTrade(int recipientId) async {
    final result = await _repo.openTrade(recipientId: recipientId);
    final trade = result.data;
    if (result.isSuccess && trade != null) {
      await loadTrades();
      return (tradeId: trade.id, error: null);
    }
    return (tradeId: null, error: _errorCodeOf(result.error ?? RepoError.operationFailed));
  }

  Future<String?> updateTradeOffer({
    required int tradeId,
    required int points,
    required List<({String type, int id})> items,
  }) async {
    final key = 'trade:$tradeId';
    if (pendingKeys.contains(key)) return null;
    pendingKeys.add(key);
    try {
      final result = await _repo.updateTradeOffer(
        tradeId: tradeId,
        points: points,
        items: items,
      );
      if (result.isSuccess) {
        await loadTrades();
        return null;
      }
      return _errorCodeOf(result.error!);
    } finally {
      pendingKeys.remove(key);
    }
  }

  Future<String?> acceptTrade(int tradeId) =>
      _tradeAction(tradeId, () => _repo.acceptTrade(tradeId));

  Future<String?> finalizeTrade(int tradeId) =>
      _tradeAction(tradeId, () => _repo.finalizeTrade(tradeId));

  Future<String?> cancelTrade(int tradeId) =>
      _tradeAction(tradeId, () => _repo.cancelTrade(tradeId));

  Future<String?> _tradeAction(
    int tradeId,
    Future<RepoResult<PointTrade>> Function() action,
  ) async {
    final key = 'trade:$tradeId';
    if (pendingKeys.contains(key)) return null;
    pendingKeys.add(key);
    try {
      final result = await action();
      if (result.isSuccess) {
        await Future.wait([loadTrades(), _reloadBalance()]);
        return null;
      }
      return _errorCodeOf(result.error!);
    } finally {
      pendingKeys.remove(key);
    }
  }

  /// 查找指定交易（先在 open 中找，再在 history 中找）。
  PointTrade? findTrade(int id) {
    for (final t in openTrades) {
      if (t.id == id) return t;
    }
    for (final t in tradeHistory) {
      if (t.id == id) return t;
    }
    return null;
  }

  // ─────────────────────────── 工具 ───────────────────────────

  String _errorCodeOf(RepoError e) {
    final code = e.code;
    if (code != null && code.isNotEmpty) return code;
    return switch (e.type) {
      RepoErrorType.network || RepoErrorType.timeout => 'network',
      RepoErrorType.tokenExpired => 'unauthorized',
      RepoErrorType.extensionUnavailable => 'extension_unavailable',
      _ => 'unknown',
    };
  }
}
