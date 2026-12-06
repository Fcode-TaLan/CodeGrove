/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:codegrove/data/api/flarum_api_client.dart';
import 'package:codegrove/data/api/flarum_query.dart';
import 'package:codegrove/data/api/json_api/json_api_document.dart';
import 'package:codegrove/data/json/json_reader.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:dio/dio.dart' show CancelToken;

import '../services/api_parsing.dart';

/// ramon-point-system 扩展的 API 客户端。
///
/// 数据来源分三类：
/// 1. 论坛 `/api` 的 `attributes.pointSystem*` —— 商店目录、权限与功能开关
/// 2. 用户 `/api/users/{id}` 的 `pointBalance` / `pointLifetime` / `equipped*`
///    / `ownedDecorationIds` —— 当前用户的积分与物品
/// 3. `/api/point-system/*` 自定义端点 —— 购买、装备、交易等写操作
class PointSystemApi {
  PointSystemApi(this.client);

  final FlarumApiClient client;

  static const String _base = '/api/point-system';

  /// 用户资源中需要请求的积分相关字段。
  static const List<String> userPointFields = [
    'pointBalance',
    'pointLifetime',
    'equippedAvatarDecorationId',
    'equippedAvatarDecorationUrl',
    'equippedNameDecorationId',
    'equippedNameDecorationSlug',
    'equippedCoverDecorationId',
    'equippedCoverDecorationUrl',
    'equippedTitleDecorationId',
    'equippedTitleDecorationSlug',
    'equippedTitleDecorationText',
    'equippedPostHighlightDecorationId',
    'equippedPostHighlightDecorationSlug',
    'ownedDecorationIds',
  ];

  // ─────────────────────────── 读取 ───────────────────────────

  /// 从论坛 `/api` 读取商店目录与权限标志。
  ///
  /// 直接复用 [ForumApi.probe] 已缓存的响应会更省流量，但目录内容依赖
  /// 当前登录用户（`isAvailable`、`allowedGroupIds` 等按 actor 计算），
  /// 登录态变化后必须重新拉取，所以这里独立请求一次。
  Future<PointShopCatalog?> fetchCatalog({CancelToken? cancelToken}) async {
    final response = await client.get<Object?>(
      '/api',
      cancelToken: cancelToken,
    );
    final document = documentOf(response.data);
    return parseCatalogDocument(document);
  }

  /// 读取指定用户的积分概览。
  ///
  /// [userId] 必须是当前登录用户 —— `ownedDecorationIds` 仅对本人可见。
  Future<PointBalance?> fetchBalance(
    int userId, {
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      '/api/users/$userId',
      query: FlarumQuery().fields('users', userPointFields).build(),
      cancelToken: cancelToken,
    );
    final document = documentOf(response.data);
    return parseBalanceDocument(document);
  }

  /// 读取交易列表（进行中 + 历史）。
  Future<PointTradeList?> fetchTrades({CancelToken? cancelToken}) async {
    final response = await client.get<Object?>(
      '$_base/trades',
      cancelToken: cancelToken,
    );
    return parseTrades(asJsonMap(response.data));
  }

  // ─────────────────────────── 购买 / 装备 ───────────────────────────

  /// 购买商店物品。
  ///
  /// 返回 `true` 表示本次新购入，`false` 表示此前已拥有（后端返回 200）。
  /// 失败时抛出 [FlarumTransportError]，`apiError.code` 为
  /// `insufficient_balance` / `sold_out` / `expired` / `group_restricted` /
  /// `not_yet_available` / `disabled` 之一。
  Future<bool> claimItem({
    required String type,
    required int id,
    CancelToken? cancelToken,
  }) async {
    final response = await client.post<Object?>(
      '$_base/claim/$id',
      data: {'type': type},
      cancelToken: cancelToken,
    );
    return response.statusCode == 201;
  }

  /// 领取用户组优惠。
  ///
  /// [mode] 为 `auto`（积分达标自动晋升）或 `purchase`（直接购买）；
  /// 传 null 时由后端根据优惠配置自动决定。
  Future<bool> claimTier({
    required int offerId,
    String? mode,
    CancelToken? cancelToken,
  }) async {
    final body = <String, Object?>{'id': offerId};
    if (mode != null && mode.isNotEmpty) body['mode'] = mode;
    await client.post<Object?>(
      '$_base/tier-claim',
      data: body,
      cancelToken: cancelToken,
    );
    return true;
  }

  /// 装备已拥有的物品。
  Future<bool> equip({
    required String type,
    required int id,
    CancelToken? cancelToken,
  }) async {
    await client.post<Object?>(
      '$_base/equip',
      data: {'type': type, 'id': id},
      cancelToken: cancelToken,
    );
    return true;
  }

  /// 卸下指定类型的装备。
  Future<bool> unequip({required String type, CancelToken? cancelToken}) async {
    await client.post<Object?>(
      '$_base/unequip',
      data: {'type': type},
      cancelToken: cancelToken,
    );
    return true;
  }

  // ─────────────────────────── 交易 ───────────────────────────

  /// 发起交易，返回新建的交易。
  Future<PointTrade?> openTrade({
    required int recipientId,
    CancelToken? cancelToken,
  }) async {
    final response = await client.post<Object?>(
      '$_base/trades',
      data: {'recipientId': recipientId},
      cancelToken: cancelToken,
    );
    return parseTrade(asJsonMap(response.data));
  }

  Future<PointTrade?> fetchTrade(int id, {CancelToken? cancelToken}) async {
    final response = await client.get<Object?>(
      '$_base/trades/$id',
      cancelToken: cancelToken,
    );
    return parseTrade(asJsonMap(response.data));
  }

  /// 更新我方的出价（积分 + 物品）。
  ///
  /// [points] 为我方愿意支付的积分；[items] 为我方提供的物品列表，
  /// 每项为 `(itemType, itemId)`。后端会整体替换我方此前的出价。
  Future<PointTrade?> updateTradeOffer({
    required int tradeId,
    required int points,
    required List<({String type, int id})> items,
    CancelToken? cancelToken,
  }) async {
    final response = await client.patch<Object?>(
      '$_base/trades/$tradeId',
      data: {
        'points': points,
        'items': [
          for (final item in items) {'itemType': item.type, 'itemId': item.id},
        ],
      },
      cancelToken: cancelToken,
    );
    return parseTrade(asJsonMap(response.data));
  }

  Future<PointTrade?> acceptTrade(int id, {CancelToken? cancelToken}) async {
    final response = await client.post<Object?>(
      '$_base/trades/$id/accept',
      cancelToken: cancelToken,
    );
    return parseTrade(asJsonMap(response.data));
  }

  /// 完成交易（双方都已接受后由任一方触发）。
  Future<PointTrade?> finalizeTrade(int id, {CancelToken? cancelToken}) async {
    final response = await client.post<Object?>(
      '$_base/trades/$id/finalize',
      cancelToken: cancelToken,
    );
    return parseTrade(asJsonMap(response.data));
  }

  Future<PointTrade?> cancelTrade(int id, {CancelToken? cancelToken}) async {
    final response = await client.post<Object?>(
      '$_base/trades/$id/cancel',
      cancelToken: cancelToken,
    );
    return parseTrade(asJsonMap(response.data));
  }

  // ─────────────────────────── 解析 ───────────────────────────

  static PointShopCatalog parseCatalogDocument(JsonApiDocument document) {
    final data = document.data;
    if (data is List) return PointShopCatalog.empty;
    final resource = data == null ? null : asJsonMap(data);
    final attrs = JsonReader(asJsonMap(resource?['attributes']));
    return parseCatalogAttributes(attrs);
  }

  static PointShopCatalog parseCatalogAttributes(JsonReader attrs) {
    List<PointShopItem> items(String key, String type) => [
      for (final raw in attrs.list(key))
        ?parseShopItem(asJsonMap(raw), type),
    ];

    final offers = <PointGroupOffer>[
      for (final raw in attrs.list('pointSystemGroupOffers'))
        ?parseGroupOffer(asJsonMap(raw)),
    ];

    return PointShopCatalog(
      avatars: items('pointSystemAvatarDecorations', PointItemType.avatar),
      names: items('pointSystemNameDecorations', PointItemType.name),
      covers: items('pointSystemCoverDecorations', PointItemType.cover),
      titles: items('pointSystemTitleDecorations', PointItemType.title),
      postHighlights: items(
        'pointSystemPostHighlightDecorations',
        PointItemType.postHighlight,
      ),
      groupOffers: offers,
      flags: PointSystemFlags(
        canViewShop: attrs.boolean('pointSystemCanViewShop'),
        canClaim: attrs.boolean('pointSystemCanClaim'),
        canManage: attrs.boolean('pointSystemCanManage'),
        tradeEnabled: attrs.boolean('pointSystemTradeEnabled'),
        canTrade: attrs.boolean('pointSystemCanTrade'),
        autoAwardsEnabled: attrs.boolean('pointSystemAutoAwardsEnabled'),
        likesEnabled: attrs.boolean('pointSystemLikesEnabled'),
        userSubmissionsEnabled: attrs.boolean(
          'pointSystemUserSubmissionsEnabled',
        ),
        catalogLimit: attrs.integer('pointSystemCatalogLimit'),
      ),
      earningRules: parseEarningRules(attrs),
      currency: parseCurrencyInfo(attrs),
    );
  }

  /// 解析积分获取规则。
  ///
  /// 这些键通过 `extend.php` 的 `serializeToForum('pointSystem.xxx', ...)`
  /// 暴露，键名带点号，与 `pointSystemCan*` 驼峰键不同。
  static PointEarningRules parseEarningRules(JsonReader attrs) {
    return PointEarningRules(
      systemEnabled: attrs.boolean('pointSystem.enabled', true),
      autoAwardsEnabled: attrs.boolean(
        'pointSystem.auto_awards_enabled',
        true,
      ),
      likesEnabled: attrs.boolean('pointSystemLikesEnabled'),
      pointsPerDiscussion: attrs.integer('pointSystem.points_per_discussion'),
      pointsPerPost: attrs.integer('pointSystem.points_per_post'),
      pointsPerLikeReceived: attrs.integer(
        'pointSystem.points_per_like_received',
      ),
      pointsPerLikeGiven: attrs.integer('pointSystem.points_per_like_given'),
      pointsPerRegistration: attrs.integer(
        'pointSystem.points_per_registration',
      ),
      dailyLoginBonus: attrs.integer('pointSystem.daily_login_bonus'),
      adminNote: attrs.string('pointSystem.earn_help_extra').trim(),
    );
  }

  /// 解析货币展示信息。
  static PointCurrencyInfo parseCurrencyInfo(JsonReader attrs) {
    return PointCurrencyInfo(
      name: attrs.string('pointSystem.currency_name').trim(),
      icon: attrs.string('pointSystem.currency_icon').trim(),
      short: attrs.string('pointSystem.points_short').trim(),
      lifetimeEnabled: attrs.boolean('pointSystem.lifetime_enabled', true),
    );
  }

  static PointShopItem? parseShopItem(JsonMap raw, String type) {
    if (raw.isEmpty) return null;
    final json = JsonReader(raw);
    final id = json.integer('id');
    if (id <= 0) return null;
    return PointShopItem(
      id: id,
      type: type,
      name: json.string('name'),
      description: json.string('description'),
      price: json.integer('price'),
      slug: json.string('slug'),
      imagePath: _nullableString(json['imagePath']),
      imageUrl: _nullableString(json['imageUrl']),
      isAnimated: json.boolean('isAnimated'),
      preset: _nullableString(json['preset']),
      customCss: _nullableString(json['customCss']),
      titleText: _nullableString(json['titleText']),
      color: _nullableString(json['color']),
      isEnabled: json.boolean('isEnabled', true),
      isAvailable: json.boolean('isAvailable', true),
      isListed: json.boolean('isListed', true),
      maxClaims: _nullableInt(json['maxClaims']),
      claimCount: json.integer('claimCount'),
      availableFrom: _nullableDateTime(json['availableFrom']),
      availableUntil: _nullableDateTime(json['availableUntil']),
      allowedGroupIds: [
        for (final value in json.list('allowedGroupIds'))
          JsonValue.asInt(value),
      ],
      status: json.string('status', 'approved'),
      creatorId: _nullableInt(json['creatorId']),
      creatorUsername: _nullableString(json['creatorUsername']),
      creatorDisplayName: _nullableString(json['creatorDisplayName']),
      creatorAvatarUrl: _nullableString(json['creatorAvatarUrl']),
    );
  }

  static PointGroupOffer? parseGroupOffer(JsonMap raw) {
    if (raw.isEmpty) return null;
    final json = JsonReader(raw);
    final id = json.integer('id');
    if (id <= 0) return null;
    return PointGroupOffer(
      id: id,
      groupId: json.integer('groupId'),
      groupName: json.string('groupName'),
      groupColor: _nullableString(json['groupColor']),
      groupIcon: _nullableString(json['groupIcon']),
      pointsRequired: json.integer('pointsRequired'),
      price: json.integer('price'),
      isAuto: json.boolean('isAuto'),
      isPurchasable: json.boolean('isPurchasable'),
      isEnabled: json.boolean('isEnabled', true),
      isAvailable: json.boolean('isAvailable', true),
      isListed: json.boolean('isListed', true),
      maxClaims: _nullableInt(json['maxClaims']),
      claimCount: json.integer('claimCount'),
      availableFrom: _nullableDateTime(json['availableFrom']),
      availableUntil: _nullableDateTime(json['availableUntil']),
      allowedGroupIds: [
        for (final value in json.list('allowedGroupIds'))
          JsonValue.asInt(value),
      ],
    );
  }

  static PointBalance parseBalanceDocument(JsonApiDocument document) {
    final data = document.data;
    if (data is! JsonMap) return PointBalance.empty;
    return parseBalanceAttributes(JsonReader(asJsonMap(data['attributes'])));
  }

  static PointBalance parseBalanceAttributes(JsonReader attrs) {
    final owned = <String, Map<int, int>>{};
    for (final raw in attrs.list('ownedDecorationIds')) {
      final entry = JsonReader(asJsonMap(raw));
      final type = entry.string('type');
      final id = entry.integer('id');
      if (type.isEmpty || id <= 0) continue;
      owned.putIfAbsent(type, () => <int, int>{})[id] = entry.integer(
        'quantity',
        1,
      );
    }

    return PointBalance(
      balance: attrs.integer('pointBalance'),
      lifetime: attrs.integer('pointLifetime'),
      equipped: PointEquipped(
        avatarId: _nullableInt(attrs['equippedAvatarDecorationId']),
        avatarUrl: _nullableString(attrs['equippedAvatarDecorationUrl']),
        nameId: _nullableInt(attrs['equippedNameDecorationId']),
        nameSlug: _nullableString(attrs['equippedNameDecorationSlug']),
        coverId: _nullableInt(attrs['equippedCoverDecorationId']),
        coverUrl: _nullableString(attrs['equippedCoverDecorationUrl']),
        titleId: _nullableInt(attrs['equippedTitleDecorationId']),
        titleSlug: _nullableString(attrs['equippedTitleDecorationSlug']),
        titleText: _nullableString(attrs['equippedTitleDecorationText']),
        postHighlightId: _nullableInt(
          attrs['equippedPostHighlightDecorationId'],
        ),
        postHighlightSlug: _nullableString(
          attrs['equippedPostHighlightDecorationSlug'],
        ),
      ),
      owned: owned,
    );
  }

  static PointTradeList parseTrades(JsonMap raw) {
    final data = raw['data'];
    if (data is! Map) return PointTradeList.empty;
    final json = JsonReader(data.cast<String, Object?>());
    return PointTradeList(
      open: [
        for (final item in json.list('open'))
          ?parseTradeItem(asJsonMap(item)),
      ],
      history: [
        for (final item in json.list('history'))
          ?parseTradeItem(asJsonMap(item)),
      ],
    );
  }

  static PointTrade? parseTrade(JsonMap raw) {
    final data = raw['data'];
    if (data is Map) return parseTradeItem(data.cast<String, Object?>());
    return parseTradeItem(raw);
  }

  static PointTrade? parseTradeItem(JsonMap raw) {
    if (raw.isEmpty || raw['id'] == null) return null;
    final json = JsonReader(raw);
    final id = json.integer('id');
    if (id <= 0) return null;
    return PointTrade(
      id: id,
      status: PointTradeStatus.parse(json.string('status')),
      initiator: _parseParty(json.map('initiator')),
      recipient: _parseParty(json.map('recipient')),
      initiatorPoints: json.integer('initiatorPoints'),
      recipientPoints: json.integer('recipientPoints'),
      initiatorAccepted: json.boolean('initiatorAccepted'),
      recipientAccepted: json.boolean('recipientAccepted'),
      cancelledById: _nullableInt(json['cancelledById']),
      updatedAt: _nullableDateTime(json['updatedAt']),
      completedAt: _nullableDateTime(json['completedAt']),
      cancelledAt: _nullableDateTime(json['cancelledAt']),
      items: [
        for (final item in json.list('items'))
          if (asJsonMap(item) case final map when map.isNotEmpty)
            PointTradeItem(
              id: JsonReader(map).integer('id'),
              ownerId: JsonReader(map).integer('ownerId'),
              itemType: JsonReader(map).string('itemType'),
              itemId: JsonReader(map).integer('itemId'),
            ),
      ],
      youAre: switch (json.string('youAre')) {
        'initiator' => PointTradeRole.initiator,
        'recipient' => PointTradeRole.recipient,
        _ => PointTradeRole.none,
      },
    );
  }

  static PointTradeParty _parseParty(JsonMap raw) {
    if (raw.isEmpty) return PointTradeParty.empty;
    final json = JsonReader(raw);
    return PointTradeParty(
      id: json.integer('id'),
      username: json.string('username'),
      displayName: json.string('displayName'),
      avatarUrl: _nullableString(json['avatarUrl']),
    );
  }

  static String? _nullableString(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static int? _nullableInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static DateTime? _nullableDateTime(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    final text = value.toString();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text);
  }
}
