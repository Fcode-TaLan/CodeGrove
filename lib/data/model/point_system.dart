/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/foundation.dart';

/// ramon-point-system 扩展的物品类型常量。
///
/// 与后端 `ShopClaim::TYPE_*` 保持一致，这些字符串直接作为
/// `/api/point-system/claim/{id}` 与 `/api/point-system/equip` 的 `type` 参数。
abstract final class PointItemType {
  static const String avatar = 'avatar_decoration';
  static const String name = 'name_decoration';
  static const String cover = 'cover_decoration';
  static const String title = 'title_decoration';
  static const String postHighlight = 'post_highlight_decoration';

  static const List<String> all = [avatar, name, cover, title, postHighlight];

  static bool isValid(String type) => all.contains(type);
}

/// 商店分区键（非物品类型的额外分区）。
abstract final class PointsSection {
  /// 用户组优惠分区（与 [PointItemType] 并列出现在商店类型选择器中）。
  static const String groupOffer = 'group_offer';
}

/// 商店中的单个可购买物品（头像框 / 名称样式 / 封面 / 头衔 / 帖子高亮）。
///
/// 字段直接对应论坛 `/api` 响应中 `pointSystem*Decorations` 数组里的元素，
/// 由 `ForumAttributes` 序列化器输出。
@immutable
class PointShopItem {
  const PointShopItem({
    required this.id,
    required this.type,
    required this.name,
    required this.price,
    this.description = '',
    this.slug = '',
    this.imagePath,
    this.imageUrl,
    this.isAnimated = false,
    this.preset,
    this.customCss,
    this.titleText,
    this.color,
    this.isEnabled = true,
    this.isAvailable = true,
    this.isListed = true,
    this.maxClaims,
    this.claimCount = 0,
    this.availableFrom,
    this.availableUntil,
    this.allowedGroupIds = const [],
    this.status = 'approved',
    this.creatorId,
    this.creatorUsername,
    this.creatorDisplayName,
    this.creatorAvatarUrl,
  });

  final int id;
  final String type;
  final String name;
  final String description;
  final int price;

  /// 名称样式 / 头衔 / 帖子高亮的 CSS 预设标识（如 `gold`、`rainbow`）。
  final String slug;

  /// 头像框 / 封面的图片地址。优先使用 [imageUrl]（管理员填写的 URL），
  /// 否则使用 [imagePath]（上传的文件路径）。
  final String? imagePath;
  final String? imageUrl;
  final bool isAnimated;

  /// 内置预设名称（名称样式 / 帖子高亮），如 `gold`。
  final String? preset;

  /// 管理员填写的自定义 CSS（已由后端清洗）。
  final String? customCss;

  /// 头衔显示文本。
  final String? titleText;

  /// 头衔颜色（十六进制，如 `#ff4dd2`）。
  final String? color;

  final bool isEnabled;
  final bool isAvailable;
  final bool isListed;
  final int? maxClaims;
  final int claimCount;
  final DateTime? availableFrom;
  final DateTime? availableUntil;
  final List<int> allowedGroupIds;
  final String status;
  final int? creatorId;
  final String? creatorUsername;
  final String? creatorDisplayName;
  final String? creatorAvatarUrl;

  bool get isApproved => status == 'approved';

  /// 是否为图片类装饰（头像框 / 封面），可以用真实图片预览。
  bool get isImageDecoration =>
      type == PointItemType.avatar || type == PointItemType.cover;

  /// 解析后的图片地址，优先 URL，其次路径。
  String? get resolvedImageUrl {
    final url = imageUrl?.trim() ?? '';
    if (url.isNotEmpty) return url;
    final path = imagePath?.trim() ?? '';
    return path.isEmpty ? null : path;
  }

  bool get isSoldOut => maxClaims != null && claimCount >= maxClaims!;

  bool get isTimeLimited => availableFrom != null || availableUntil != null;

  bool isWithinWindow(DateTime now) {
    if (availableFrom != null && now.isBefore(availableFrom!)) return false;
    if (availableUntil != null && now.isAfter(availableUntil!)) return false;
    return true;
  }

  /// 当前时刻是否在可用时间窗内。
  bool get isCurrentlyAvailable => isWithinWindow(DateTime.now());

  bool get hasLimitedStock => maxClaims != null;

  int? get remainingStock {
    final max = maxClaims;
    if (max == null) return null;
    return (max - claimCount).clamp(0, max);
  }

  /// 用于 CSS 预设渲染的标识：优先 [preset]，否则 [slug]。
  String get styleKey {
    final p = preset?.trim() ?? '';
    if (p.isNotEmpty) return p;
    return slug;
  }

  PointShopItem copyWith({
    int? id,
    String? type,
    String? name,
    String? description,
    int? price,
    String? slug,
    String? imagePath,
    String? imageUrl,
    bool? isAnimated,
    String? preset,
    String? customCss,
    String? titleText,
    String? color,
    bool? isEnabled,
    bool? isAvailable,
    bool? isListed,
    int? maxClaims,
    int? claimCount,
    DateTime? availableFrom,
    DateTime? availableUntil,
    List<int>? allowedGroupIds,
    String? status,
    int? creatorId,
    String? creatorUsername,
    String? creatorDisplayName,
    String? creatorAvatarUrl,
  }) {
    return PointShopItem(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      slug: slug ?? this.slug,
      imagePath: imagePath ?? this.imagePath,
      imageUrl: imageUrl ?? this.imageUrl,
      isAnimated: isAnimated ?? this.isAnimated,
      preset: preset ?? this.preset,
      customCss: customCss ?? this.customCss,
      titleText: titleText ?? this.titleText,
      color: color ?? this.color,
      isEnabled: isEnabled ?? this.isEnabled,
      isAvailable: isAvailable ?? this.isAvailable,
      isListed: isListed ?? this.isListed,
      maxClaims: maxClaims ?? this.maxClaims,
      claimCount: claimCount ?? this.claimCount,
      availableFrom: availableFrom ?? this.availableFrom,
      availableUntil: availableUntil ?? this.availableUntil,
      allowedGroupIds: allowedGroupIds ?? this.allowedGroupIds,
      status: status ?? this.status,
      creatorId: creatorId ?? this.creatorId,
      creatorUsername: creatorUsername ?? this.creatorUsername,
      creatorDisplayName: creatorDisplayName ?? this.creatorDisplayName,
      creatorAvatarUrl: creatorAvatarUrl ?? this.creatorAvatarUrl,
    );
  }
}

/// 用户组优惠（积分达到门槛自动晋升，或直接用积分购买）。
@immutable
class PointGroupOffer {
  const PointGroupOffer({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.pointsRequired,
    required this.price,
    this.groupColor,
    this.groupIcon,
    this.isAuto = false,
    this.isPurchasable = false,
    this.isEnabled = true,
    this.isAvailable = true,
    this.isListed = true,
    this.maxClaims,
    this.claimCount = 0,
    this.availableFrom,
    this.availableUntil,
    this.allowedGroupIds = const [],
  });

  final int id;
  final int groupId;
  final String groupName;
  final String? groupColor;
  final String? groupIcon;
  final int pointsRequired;
  final int price;
  final bool isAuto;
  final bool isPurchasable;
  final bool isEnabled;
  final bool isAvailable;
  final bool isListed;
  final int? maxClaims;
  final int claimCount;
  final DateTime? availableFrom;
  final DateTime? availableUntil;
  final List<int> allowedGroupIds;

  bool get isSoldOut => maxClaims != null && claimCount >= maxClaims!;

  int? get remainingStock {
    final max = maxClaims;
    if (max == null) return null;
    return (max - claimCount).clamp(0, max);
  }

  /// 用户组颜色（解析十六进制字符串，失败返回 null）。
  ///
  /// 返回 ARGB 整数值而非 `Color`，让数据层不依赖 Flutter 绘制库。
  int? get parsedColorValue {
    final raw = groupColor?.trim() ?? '';
    if (raw.isEmpty) return null;
    var hex = raw.replaceFirst('#', '');
    if (hex.length == 3) {
      hex = hex.split('').map((c) => '$c$c').join();
    }
    if (hex.length == 6) hex = 'FF$hex';
    return int.tryParse(hex, radix: 16);
  }
}

/// 用户当前已装备的装饰（来自 User 资源的 `equipped*` 字段）。
@immutable
class PointEquipped {
  const PointEquipped({
    this.avatarId,
    this.avatarUrl,
    this.nameId,
    this.nameSlug,
    this.coverId,
    this.coverUrl,
    this.titleId,
    this.titleSlug,
    this.titleText,
    this.postHighlightId,
    this.postHighlightSlug,
  });

  final int? avatarId;
  final String? avatarUrl;
  final int? nameId;
  final String? nameSlug;
  final int? coverId;
  final String? coverUrl;
  final int? titleId;
  final String? titleSlug;
  final String? titleText;
  final int? postHighlightId;
  final String? postHighlightSlug;

  static const empty = PointEquipped();

  bool get isEmpty =>
      avatarId == null &&
      nameId == null &&
      coverId == null &&
      titleId == null &&
      postHighlightId == null;

  int? idFor(String type) => switch (type) {
    PointItemType.avatar => avatarId,
    PointItemType.name => nameId,
    PointItemType.cover => coverId,
    PointItemType.title => titleId,
    PointItemType.postHighlight => postHighlightId,
    _ => null,
  };

  bool isEquipped(String type, int id) => idFor(type) == id;

  PointEquipped copyWith({
    Object? avatarId = _sentinel,
    Object? avatarUrl = _sentinel,
    Object? nameId = _sentinel,
    Object? nameSlug = _sentinel,
    Object? coverId = _sentinel,
    Object? coverUrl = _sentinel,
    Object? titleId = _sentinel,
    Object? titleSlug = _sentinel,
    Object? titleText = _sentinel,
    Object? postHighlightId = _sentinel,
    Object? postHighlightSlug = _sentinel,
  }) {
    T? pick<T>(Object? value, T? current) =>
        identical(value, _sentinel) ? current : value as T?;
    return PointEquipped(
      avatarId: pick(avatarId, this.avatarId),
      avatarUrl: pick(avatarUrl, this.avatarUrl),
      nameId: pick(nameId, this.nameId),
      nameSlug: pick(nameSlug, this.nameSlug),
      coverId: pick(coverId, this.coverId),
      coverUrl: pick(coverUrl, this.coverUrl),
      titleId: pick(titleId, this.titleId),
      titleSlug: pick(titleSlug, this.titleSlug),
      titleText: pick(titleText, this.titleText),
      postHighlightId: pick(postHighlightId, this.postHighlightId),
      postHighlightSlug: pick(postHighlightSlug, this.postHighlightSlug),
    );
  }

  /// 返回装备/卸下指定类型后的新状态。
  PointEquipped withEquipped(String type, int? id, {PointShopItem? item}) {
    switch (type) {
      case PointItemType.avatar:
        return copyWith(
          avatarId: id,
          avatarUrl: id == null ? null : item?.resolvedImageUrl,
        );
      case PointItemType.name:
        return copyWith(
          nameId: id,
          nameSlug: id == null ? null : item?.slug,
        );
      case PointItemType.cover:
        return copyWith(
          coverId: id,
          coverUrl: id == null ? null : item?.resolvedImageUrl,
        );
      case PointItemType.title:
        return copyWith(
          titleId: id,
          titleSlug: id == null ? null : item?.slug,
          titleText: id == null ? null : item?.titleText,
        );
      case PointItemType.postHighlight:
        return copyWith(
          postHighlightId: id,
          postHighlightSlug: id == null ? null : item?.slug,
        );
    }
    return this;
  }

  /// 返回卸下指定类型后的新状态。
  PointEquipped withUnequipped(String type) => withEquipped(type, null);
}

const Object _sentinel = Object();

/// 用户积分概览（余额 + 累计 + 已装备 + 已拥有）。
@immutable
class PointBalance {
  const PointBalance({
    required this.balance,
    required this.lifetime,
    this.equipped = PointEquipped.empty,
    this.owned = const {},
  });

  final int balance;
  final int lifetime;
  final PointEquipped equipped;

  /// 已拥有的物品：`type -> {id -> quantity}`。
  final Map<String, Map<int, int>> owned;

  static const empty = PointBalance(balance: 0, lifetime: 0);

  bool owns(String type, int id) => (owned[type]?[id] ?? 0) > 0;

  int ownedQuantity(String type, int id) => owned[type]?[id] ?? 0;

  int get ownedCount =>
      owned.values.fold(0, (sum, items) => sum + items.length);

  Set<int> ownedIds(String type) => owned[type]?.keys.toSet() ?? const {};

  PointBalance copyWith({
    int? balance,
    int? lifetime,
    PointEquipped? equipped,
    Map<String, Map<int, int>>? owned,
  }) {
    return PointBalance(
      balance: balance ?? this.balance,
      lifetime: lifetime ?? this.lifetime,
      equipped: equipped ?? this.equipped,
      owned: owned ?? this.owned,
    );
  }
}

/// 积分系统的权限与功能开关（来自论坛 `/api` 的 `pointSystem*` 属性）。
@immutable
class PointSystemFlags {
  const PointSystemFlags({
    this.canViewShop = false,
    this.canClaim = false,
    this.canManage = false,
    this.tradeEnabled = false,
    this.canTrade = false,
    this.autoAwardsEnabled = false,
    this.likesEnabled = false,
    this.userSubmissionsEnabled = false,
    this.catalogLimit = 0,
  });

  final bool canViewShop;
  final bool canClaim;
  final bool canManage;
  final bool tradeEnabled;
  final bool canTrade;
  final bool autoAwardsEnabled;
  final bool likesEnabled;
  final bool userSubmissionsEnabled;
  final int catalogLimit;

  static const none = PointSystemFlags();

  /// 交易功能是否对当前用户可用（需同时满足全局开关与个人权限）。
  bool get tradeAvailable => tradeEnabled && canTrade;

  PointSystemFlags copyWith({
    bool? canViewShop,
    bool? canClaim,
    bool? canManage,
    bool? tradeEnabled,
    bool? canTrade,
    bool? autoAwardsEnabled,
    bool? likesEnabled,
    bool? userSubmissionsEnabled,
    int? catalogLimit,
  }) {
    return PointSystemFlags(
      canViewShop: canViewShop ?? this.canViewShop,
      canClaim: canClaim ?? this.canClaim,
      canManage: canManage ?? this.canManage,
      tradeEnabled: tradeEnabled ?? this.tradeEnabled,
      canTrade: canTrade ?? this.canTrade,
      autoAwardsEnabled: autoAwardsEnabled ?? this.autoAwardsEnabled,
      likesEnabled: likesEnabled ?? this.likesEnabled,
      userSubmissionsEnabled:
          userSubmissionsEnabled ?? this.userSubmissionsEnabled,
      catalogLimit: catalogLimit ?? this.catalogLimit,
    );
  }
}

/// 积分获取规则数值（来自论坛 `/api` 的 `pointSystem.points_per_*` 属性）。
///
/// 与扩展前端 `HowToEarn.tsx` 的 `earnRules()` 保持一致：仅展示数值大于 0
/// 的规则；自动奖励关闭或系统关闭时为空列表。
@immutable
class PointEarningRules {
  const PointEarningRules({
    this.systemEnabled = true,
    this.autoAwardsEnabled = true,
    this.likesEnabled = false,
    this.pointsPerDiscussion = 0,
    this.pointsPerPost = 0,
    this.pointsPerLikeReceived = 0,
    this.pointsPerLikeGiven = 0,
    this.pointsPerRegistration = 0,
    this.dailyLoginBonus = 0,
    this.adminNote = '',
  });

  final bool systemEnabled;
  final bool autoAwardsEnabled;

  /// 点赞相关规则是否启用（`pointSystemLikesEnabled`）。
  final bool likesEnabled;
  final int pointsPerDiscussion;
  final int pointsPerPost;
  final int pointsPerLikeReceived;
  final int pointsPerLikeGiven;
  final int pointsPerRegistration;
  final int dailyLoginBonus;

  /// 管理员填写的补充说明（纯文本）。
  final String adminNote;

  static const none = PointEarningRules();

  /// 是否有可展示的规则或说明。
  bool get hasContent =>
      !systemEnabled ||
      !autoAwardsEnabled ||
      activeRules.isNotEmpty ||
      adminNote.trim().isNotEmpty;

  /// 当前生效的规则（数值 > 0），顺序与扩展一致。
  List<PointEarningRule> get activeRules {
    if (!systemEnabled || !autoAwardsEnabled) return const [];
    return <PointEarningRule>[
      if (pointsPerDiscussion > 0)
        PointEarningRule(
          key: 'discussion',
          icon: 'fas fa-comments',
          points: pointsPerDiscussion,
        ),
      if (pointsPerPost > 0)
        PointEarningRule(key: 'post', icon: 'fas fa-reply', points: pointsPerPost),
      if (dailyLoginBonus > 0)
        PointEarningRule(
          key: 'daily_login',
          icon: 'fas fa-calendar-check',
          points: dailyLoginBonus,
        ),
      if (pointsPerRegistration > 0)
        PointEarningRule(
          key: 'registration',
          icon: 'fas fa-user-plus',
          points: pointsPerRegistration,
        ),
      if (likesEnabled && pointsPerLikeReceived > 0)
        PointEarningRule(
          key: 'like_received',
          icon: 'fas fa-heart',
          points: pointsPerLikeReceived,
        ),
      if (likesEnabled && pointsPerLikeGiven > 0)
        PointEarningRule(
          key: 'like_given',
          icon: 'fas fa-thumbs-up',
          points: pointsPerLikeGiven,
        ),
    ];
  }

  PointEarningRules copyWith({
    bool? systemEnabled,
    bool? autoAwardsEnabled,
    bool? likesEnabled,
    int? pointsPerDiscussion,
    int? pointsPerPost,
    int? pointsPerLikeReceived,
    int? pointsPerLikeGiven,
    int? pointsPerRegistration,
    int? dailyLoginBonus,
    String? adminNote,
  }) {
    return PointEarningRules(
      systemEnabled: systemEnabled ?? this.systemEnabled,
      autoAwardsEnabled: autoAwardsEnabled ?? this.autoAwardsEnabled,
      likesEnabled: likesEnabled ?? this.likesEnabled,
      pointsPerDiscussion: pointsPerDiscussion ?? this.pointsPerDiscussion,
      pointsPerPost: pointsPerPost ?? this.pointsPerPost,
      pointsPerLikeReceived:
          pointsPerLikeReceived ?? this.pointsPerLikeReceived,
      pointsPerLikeGiven: pointsPerLikeGiven ?? this.pointsPerLikeGiven,
      pointsPerRegistration:
          pointsPerRegistration ?? this.pointsPerRegistration,
      dailyLoginBonus: dailyLoginBonus ?? this.dailyLoginBonus,
      adminNote: adminNote ?? this.adminNote,
    );
  }
}

/// 积分货币的展示信息（来自论坛 `/api` 的 `pointSystem.currency_*` 属性）。
@immutable
class PointCurrencyInfo {
  const PointCurrencyInfo({
    this.name = '',
    this.icon = '',
    this.short = '',
    this.lifetimeEnabled = true,
  });

  /// 货币名称（如「积分」），为空时使用本地化默认值。
  final String name;

  /// FontAwesome 图标类名（如 `fas fa-coins`），为空时使用内置图标。
  final String icon;

  /// 货币缩写（如 `pts`）。
  final String short;

  /// 是否展示累计获得积分。
  final bool lifetimeEnabled;

  static const none = PointCurrencyInfo();

  PointCurrencyInfo copyWith({
    String? name,
    String? icon,
    String? short,
    bool? lifetimeEnabled,
  }) {
    return PointCurrencyInfo(
      name: name ?? this.name,
      icon: icon ?? this.icon,
      short: short ?? this.short,
      lifetimeEnabled: lifetimeEnabled ?? this.lifetimeEnabled,
    );
  }
}

/// 完整的商店目录（六类物品 + 权限标志）。
@immutable
class PointShopCatalog {
  const PointShopCatalog({
    this.avatars = const [],
    this.names = const [],
    this.covers = const [],
    this.titles = const [],
    this.postHighlights = const [],
    this.groupOffers = const [],
    this.flags = PointSystemFlags.none,
    this.earningRules = PointEarningRules.none,
    this.currency = PointCurrencyInfo.none,
  });

  final List<PointShopItem> avatars;
  final List<PointShopItem> names;
  final List<PointShopItem> covers;
  final List<PointShopItem> titles;
  final List<PointShopItem> postHighlights;
  final List<PointGroupOffer> groupOffers;
  final PointSystemFlags flags;
  final PointEarningRules earningRules;
  final PointCurrencyInfo currency;

  static const empty = PointShopCatalog();

  bool get isEmpty =>
      avatars.isEmpty &&
      names.isEmpty &&
      covers.isEmpty &&
      titles.isEmpty &&
      postHighlights.isEmpty &&
      groupOffers.isEmpty;

  int get totalCount =>
      avatars.length +
      names.length +
      covers.length +
      titles.length +
      postHighlights.length +
      groupOffers.length;

  List<PointShopItem> itemsFor(String type) => switch (type) {
    PointItemType.avatar => avatars,
    PointItemType.name => names,
    PointItemType.cover => covers,
    PointItemType.title => titles,
    PointItemType.postHighlight => postHighlights,
    _ => const [],
  };

  PointShopItem? findItem(String type, int id) {
    for (final item in itemsFor(type)) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// 所有物品的扁平列表（不含用户组优惠）。
  List<PointShopItem> get allItems => [
    ...avatars,
    ...names,
    ...covers,
    ...titles,
    ...postHighlights,
  ];

  PointShopCatalog copyWith({
    List<PointShopItem>? avatars,
    List<PointShopItem>? names,
    List<PointShopItem>? covers,
    List<PointShopItem>? titles,
    List<PointShopItem>? postHighlights,
    List<PointGroupOffer>? groupOffers,
    PointSystemFlags? flags,
    PointEarningRules? earningRules,
    PointCurrencyInfo? currency,
  }) {
    return PointShopCatalog(
      avatars: avatars ?? this.avatars,
      names: names ?? this.names,
      covers: covers ?? this.covers,
      titles: titles ?? this.titles,
      postHighlights: postHighlights ?? this.postHighlights,
      groupOffers: groupOffers ?? this.groupOffers,
      flags: flags ?? this.flags,
      earningRules: earningRules ?? this.earningRules,
      currency: currency ?? this.currency,
    );
  }
}

/// 已拥有的物品记录（结合目录信息与装备状态，供「我的物品」页使用）。
@immutable
class OwnedPointItem {
  const OwnedPointItem({
    required this.item,
    required this.quantity,
    required this.isEquipped,
  });

  final PointShopItem item;
  final int quantity;
  final bool isEquipped;
}

/// 交易参与方（发起方或接收方）。
@immutable
class PointTradeParty {
  const PointTradeParty({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl,
  });

  final int id;
  final String username;
  final String displayName;
  final String? avatarUrl;

  static const empty = PointTradeParty(id: 0, username: '', displayName: '');

  String get label => displayName.isNotEmpty ? displayName : username;
}

/// 交易中的单个物品。
@immutable
class PointTradeItem {
  const PointTradeItem({
    required this.id,
    required this.ownerId,
    required this.itemType,
    required this.itemId,
  });

  final int id;
  final int ownerId;
  final String itemType;
  final int itemId;
}

/// 交易状态。
enum PointTradeStatus {
  pending,
  completed,
  cancelled,
  unknown;

  static PointTradeStatus parse(String? raw) => switch (raw) {
    'pending' => PointTradeStatus.pending,
    'completed' => PointTradeStatus.completed,
    'cancelled' => PointTradeStatus.cancelled,
    _ => PointTradeStatus.unknown,
  };

  String get apiValue => switch (this) {
    PointTradeStatus.pending => 'pending',
    PointTradeStatus.completed => 'completed',
    PointTradeStatus.cancelled => 'cancelled',
    PointTradeStatus.unknown => 'pending',
  };
}

/// 当前用户在交易中的角色。
enum PointTradeRole { initiator, recipient, none }

/// 一笔用户间交易。
@immutable
class PointTrade {
  const PointTrade({
    required this.id,
    required this.status,
    required this.initiator,
    required this.recipient,
    required this.initiatorPoints,
    required this.recipientPoints,
    required this.initiatorAccepted,
    required this.recipientAccepted,
    required this.items,
    this.cancelledById,
    this.updatedAt,
    this.completedAt,
    this.cancelledAt,
    this.youAre = PointTradeRole.none,
  });

  final int id;
  final PointTradeStatus status;
  final PointTradeParty initiator;
  final PointTradeParty recipient;
  final int initiatorPoints;
  final int recipientPoints;
  final bool initiatorAccepted;
  final bool recipientAccepted;
  final List<PointTradeItem> items;
  final int? cancelledById;
  final DateTime? updatedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;
  final PointTradeRole youAre;

  bool get isPending => status == PointTradeStatus.pending;
  bool get isCompleted => status == PointTradeStatus.completed;
  bool get isCancelled => status == PointTradeStatus.cancelled;

  bool get bothAccepted => initiatorAccepted && recipientAccepted;

  bool acceptedBy(int userId) {
    if (userId == initiator.id) return initiatorAccepted;
    if (userId == recipient.id) return recipientAccepted;
    return false;
  }

  /// 对方（相对于当前用户）。
  PointTradeParty counterparty(int myUserId) =>
      myUserId == initiator.id ? recipient : initiator;

  /// 我方出价积分。
  int myPoints(int myUserId) =>
      myUserId == initiator.id ? initiatorPoints : recipientPoints;

  /// 对方出价积分。
  int theirPoints(int myUserId) =>
      myUserId == initiator.id ? recipientPoints : initiatorPoints;

  /// 我方提供的物品。
  List<PointTradeItem> myItems(int myUserId) =>
      items.where((i) => i.ownerId == myUserId).toList(growable: false);

  /// 对方提供的物品。
  List<PointTradeItem> theirItems(int myUserId) =>
      items.where((i) => i.ownerId != myUserId).toList(growable: false);

  bool involves(int userId) =>
      userId == initiator.id || userId == recipient.id;
}

/// 交易列表（进行中 + 历史）。
@immutable
class PointTradeList {
  const PointTradeList({this.open = const [], this.history = const []});

  final List<PointTrade> open;
  final List<PointTrade> history;

  static const empty = PointTradeList();

  bool get isEmpty => open.isEmpty && history.isEmpty;
}

/// 积分获取规则条目（用于「如何获取积分」说明）。
///
/// [key] 对应本地化键（`discussion` / `post` / `daily_login` / `registration`
/// / `like_received` / `like_given`），文案由 UI 层按 key 查表。
@immutable
class PointEarningRule {
  const PointEarningRule({required this.key, required this.icon, this.points});

  final String key;
  final String icon;
  final int? points;
}

/// 积分页面所需的全部数据快照。
@immutable
class PointSystemSnapshot {
  const PointSystemSnapshot({
    required this.balance,
    required this.catalog,
    this.trades = PointTradeList.empty,
  });

  final PointBalance balance;
  final PointShopCatalog catalog;
  final PointTradeList trades;

  static const empty = PointSystemSnapshot(
    balance: PointBalance.empty,
    catalog: PointShopCatalog.empty,
  );

  PointSystemSnapshot copyWith({
    PointBalance? balance,
    PointShopCatalog? catalog,
    PointTradeList? trades,
  }) {
    return PointSystemSnapshot(
      balance: balance ?? this.balance,
      catalog: catalog ?? this.catalog,
      trades: trades ?? this.trades,
    );
  }
}
