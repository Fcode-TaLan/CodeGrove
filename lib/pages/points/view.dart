/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/points/controller.dart';
import 'package:codegrove/pages/points/decoration_preview.dart';
import 'package:codegrove/pages/points/widgets/balance_card.dart';
import 'package:codegrove/pages/points/widgets/earning_rules_card.dart';
import 'package:codegrove/pages/points/widgets/shop_grid.dart';
import 'package:codegrove/pages/points/widgets/owned_list.dart';
import 'package:codegrove/pages/points/widgets/trade_list.dart';
import 'package:codegrove/utils/setting_util.dart';
import 'package:codegrove/widgets/shared_notice.dart';
import 'package:codegrove/widgets/two_column_loading_skeleton.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';

class PointsPage extends StatefulWidget {
  const PointsPage({super.key});

  @override
  State<StatefulWidget> createState() => _PointsPageState();
}

class _PointsPageState extends State<PointsPage>
    with AutomaticKeepAliveClientMixin {
  late final PointsController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<PointsController>(tag: PointsController.tag)
        ? Get.find<PointsController>(tag: PointsController.tag)
        : Get.put(PointsController(), tag: PointsController.tag);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      controller.ensureLoaded();
    });
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          // 与首页 / 通知页一致：页头需要 pageHeadPadding 留出窗口边缘间距。
          Padding(
            padding: ForumLayout.pageHeadPadding,
            child: ForumPageHead(
              title: l10n.pointsTitle,
              subtitle: l10n.pointsSubtitle,
            ),
          ),
          Obx(() {
            if (!controller.isLoggedIn) {
              return Expanded(
                child: NoticeWidget(
                  emoji: '🪙',
                  title: l10n.pointsLoginRequiredTitle,
                  tips: l10n.pointsLoginRequiredTips,
                ),
              );
            }
            final showLoading = controller.isLoading.value;
            final hasData =
                controller.balance.value != null ||
                !controller.catalog.value.isEmpty;
            if (!controller.hasLoaded.value ||
                (showLoading && !hasData)) {
              return const Expanded(child: _PointsLoadingSkeleton());
            }
            final err = controller.error.value;
            if (err != null && !hasData) {
              return Expanded(
                child: NoticeWidget(
                  emoji: '⚠️',
                  title: l10n.pointsLoadFailedTitle,
                  tips: _errorTips(l10n, err),
                ),
              );
            }
            return Expanded(
              child: Column(
                children: [
                  _PointsTabBar(controller: controller, l10n: l10n),
                  Expanded(
                    child: FUIRefresh(
                      onRefresh: controller.refresh,
                      refreshOnStart: false,
                      loadEnabled: false,
                      childBuilder: (context, physics) => Obx(
                        () => CustomScrollView(
                          physics: physics,
                          slivers: [
                            ..._buildTab(context, l10n),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: FUITokens.gap24),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  List<Widget> _buildTab(BuildContext context, AppLocalizations l10n) {
    return switch (controller.currentTab.value) {
      PointsTab.overview => _overviewSlivers(context, l10n),
      PointsTab.shop => _shopSlivers(context, l10n),
      PointsTab.owned => _ownedSlivers(context, l10n),
      PointsTab.trades => _tradesSlivers(context, l10n),
    };
  }

  /// 空状态 / 不可用提示：与列表内容保持相同的水平边距。
  static Widget _noticeSliver({
    required String emoji,
    required String title,
    required String tips,
  }) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ForumLayout.edge),
        child: NoticeWidget(emoji: emoji, title: title, tips: tips),
      ),
    );
  }

  List<Widget> _overviewSlivers(BuildContext context, AppLocalizations l10n) {
    final balance = controller.balance.value;
    final catalog = controller.catalog.value;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          ForumLayout.edge,
          0,
          ForumLayout.edge,
          ForumLayout.sectionGap,
        ),
        sliver: SliverToBoxAdapter(
          child: PointsBalanceCard(
            balance: balance?.balance ?? 0,
            lifetime: balance?.lifetime ?? 0,
            equipped: balance?.equipped ?? const PointEquipped(),
            avatarUrl: controller.myAvatarUrl,
            catalog: catalog,
          ),
        ),
      ),
      if (controller.earningRules.hasContent)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            ForumLayout.edge,
            0,
            ForumLayout.edge,
            ForumLayout.sectionGap,
          ),
          sliver: SliverToBoxAdapter(
            child: PointsEarningRulesCard(rules: controller.earningRules),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: ForumLayout.edge),
        sliver: SliverToBoxAdapter(
          child: _EquippedSummary(
            equipped: balance?.equipped ?? const PointEquipped(),
            catalog: catalog,
            l10n: l10n,
          ),
        ),
      ),
    ];
  }

  List<Widget> _shopSlivers(BuildContext context, AppLocalizations l10n) {
    final catalog = controller.catalog.value;
    final types = controller.availableShopTypes;
    if (!catalog.flags.canViewShop) {
      return [
        _noticeSliver(
          emoji: '🔒',
          title: l10n.pointsShopUnavailableTitle,
          tips: l10n.pointsShopUnavailableTips,
        ),
      ];
    }
    if (types.isEmpty) {
      return [
        _noticeSliver(
          emoji: '🏪',
          title: l10n.pointsShopEmptyTitle,
          tips: l10n.pointsShopEmptyTips,
        ),
      ];
    }
    final selected = controller.shopType.value;
    final sectionEmpty = !controller.hasItemsFor(selected);
    return [
      SliverToBoxAdapter(
        child: _TypeSelector(
          types: types,
          selected: selected,
          onSelected: controller.selectShopType,
          l10n: l10n,
        ),
      ),
      if (sectionEmpty)
        _noticeSliver(
          emoji: '🪙',
          title: l10n.pointsSectionEmptyTitle,
          tips: l10n.pointsSectionEmptyTips,
        )
      else if (controller.isGroupOfferSection)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: ForumLayout.edge),
          sliver: SliverToBoxAdapter(
            child: PointsGroupOfferList(
              offers: catalog.groupOffers,
              controller: controller,
              l10n: l10n,
            ),
          ),
        )
      else
        PointsShopGrid(
          items: catalog.itemsFor(selected),
          controller: controller,
          l10n: l10n,
        ),
    ];
  }

  List<Widget> _ownedSlivers(BuildContext context, AppLocalizations l10n) {
    final types = controller.availableShopTypes;
    final items = controller.ownedItemsFor(controller.ownedType.value);
    final owned = controller.balance.value;
    final hasAnything =
        owned != null &&
        PointItemType.all.any(
          (t) => owned.ownedIds(t).isNotEmpty || owned.equipped.idFor(t) != null,
        );
    if (!hasAnything) {
      return [
        _noticeSliver(
          emoji: '🎒',
          title: l10n.pointsOwnedEmptyTitle,
          tips: l10n.pointsOwnedEmptyTips,
        ),
      ];
    }
    return [
      SliverToBoxAdapter(
        child: _TypeSelector(
          types: types,
          selected: controller.ownedType.value,
          onSelected: controller.selectOwnedType,
          l10n: l10n,
        ),
      ),
      if (items.isEmpty)
        _noticeSliver(
          emoji: '🎒',
          title: l10n.pointsSectionEmptyTitle,
          tips: l10n.pointsSectionEmptyTips,
        )
      else
        PointsOwnedList(items: items, controller: controller, l10n: l10n),
    ];
  }

  List<Widget> _tradesSlivers(BuildContext context, AppLocalizations l10n) {
    if (!controller.tradeAvailable) {
      return [
        _noticeSliver(
          emoji: '🤝',
          title: l10n.pointsTradeUnavailableTitle,
          tips: l10n.pointsTradeUnavailableTips,
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          ForumLayout.edge,
          0,
          ForumLayout.edge,
          ForumLayout.sectionGap,
        ),
        sliver: SliverToBoxAdapter(
          child: PointsTradeList(
            openTrades: controller.openTrades,
            history: controller.tradeHistory,
            controller: controller,
            l10n: l10n,
          ),
        ),
      ),
    ];
  }

  String _errorTips(AppLocalizations l10n, RepoError err) {
    return switch (err.type) {
      RepoErrorType.extensionUnavailable => l10n.pointsExtensionMissingTips,
      RepoErrorType.network || RepoErrorType.timeout => l10n.pointsNetworkErrorTips,
      _ => l10n.pointsLoadFailedTips,
    };
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 标签栏
// ═══════════════════════════════════════════════════════════════════════════

class _PointsTabBar extends StatelessWidget {
  const _PointsTabBar({required this.controller, required this.l10n});

  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (tab: PointsTab.overview, label: l10n.pointsTabOverview, icon: ForumIcons.points),
      (tab: PointsTab.shop, label: l10n.pointsTabShop, icon: ForumIcons.shop),
      (tab: PointsTab.owned, label: l10n.pointsTabOwned, icon: ForumIcons.backpack),
      (tab: PointsTab.trades, label: l10n.pointsTabTrades, icon: ForumIcons.trade),
    ];
    return Obx(() {
      final showTrades = controller.tradeAvailable;
      final visible = [
        for (final t in tabs)
          if (t.tab != PointsTab.trades || showTrades) t,
      ];
      var index = visible.indexWhere((t) => t.tab == controller.currentTab.value);
      if (index < 0) index = 0;
      return FUIButtonGroupTabBar(
        padding: const EdgeInsets.fromLTRB(
          ForumLayout.edge,
          0,
          ForumLayout.edge,
          ForumLayout.cardGap,
        ),
        items: [
          for (final t in visible)
            FUIButtonGroupTabItem(icon: t.icon, label: t.label),
        ],
        selectedIndex: index,
        onSelected: (i) => controller.selectTab(visible[i].tab),
        showLabels: !SettingsUtil.buttonGroupIconOnly,
        alignment: SettingsUtil.buttonGroupAlignment.alignment,
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 物品类型选择器
// ═══════════════════════════════════════════════════════════════════════════

class _TypeSelector extends StatelessWidget {
  const _TypeSelector({
    required this.types,
    required this.selected,
    required this.onSelected,
    required this.l10n,
  });

  final List<String> types;
  final String selected;
  final ValueChanged<String> onSelected;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: ForumLayout.edge),
        itemCount: types.length,
        separatorBuilder: (_, _) => const SizedBox(width: FUITokens.gap8),
        itemBuilder: (context, i) {
          final type = types[i];
          final isSelected = type == selected;
          return Center(
            child: _TypeChip(
              label: pointItemTypeLabel(l10n, type),
              icon: pointItemTypeIcon(type),
              selected: isSelected,
              onTap: () => onSelected(type),
            ),
          );
        },
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = selected ? colors.primary : colors.textSecondary;
    return Material(
      color: selected ? colors.primarySoft : colors.surface,
      borderRadius: BorderRadius.circular(FUITokens.radiusFull),
      child: InkWell(
        borderRadius: BorderRadius.circular(FUITokens.radiusFull),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: FUITokens.gap12,
            vertical: FUITokens.gap6,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusFull),
            border: Border.all(
              color: selected ? colors.primary : colors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: FUITokens.gap6),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 已装备摘要
// ═══════════════════════════════════════════════════════════════════════════

class _EquippedSummary extends StatelessWidget {
  const _EquippedSummary({
    required this.equipped,
    required this.catalog,
    required this.l10n,
  });

  final PointEquipped equipped;
  final PointShopCatalog catalog;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (final type in PointItemType.all) {
      final id = equipped.idFor(type);
      final item = id == null ? null : catalog.findItem(type, id);
      rows.add(
        FUITile(
          icon: pointItemTypeIcon(type),
          title: pointItemTypeLabel(l10n, type),
          subtitle: item?.name ?? l10n.pointsNoneEquipped,
          leading: item == null
              ? null
              : SizedBox(
                  width: 36,
                  height: 36,
                  child: Center(
                    child: DecorationPreview(
                      item: item,
                      compact: true,
                      username: '',
                    ),
                  ),
                ),
          trailing: id == null
              ? null
              : FUITag(label: l10n.pointsEquipped, variant: FUITagVariant.primary),
          showChevron: false,
        ),
      );
    }
    return FUISection(title: l10n.pointsEquippedSection, children: rows);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 骨架屏
// ═══════════════════════════════════════════════════════════════════════════

class _PointsLoadingSkeleton extends StatelessWidget {
  const _PointsLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return TwoColumnLoadingSkeleton(
      cardHeight: 120,
      reservedHeight: 120,
      maxRows: 4,
      itemBuilder: (context, palette) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(FUITokens.radiusLg),
          border: Border.all(color: context.colors.border),
        ),
        child: SizedBox(
          height: 120,
          child: Padding(
            padding: const EdgeInsets.all(FUITokens.gap12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(width: 96, height: 24, decoration: palette.line()),
                Container(
                  width: double.infinity,
                  height: 12,
                  decoration: palette.block(radius: FUITokens.radiusSm),
                ),
                FractionallySizedBox(
                  widthFactor: 0.6,
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 12,
                    decoration: palette.block(radius: FUITokens.radiusSm),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 共享工具：类型标签 / 图标 / 错误码文案
// ═══════════════════════════════════════════════════════════════════════════

String pointItemTypeLabel(AppLocalizations l10n, String type) => switch (type) {
  PointsSection.groupOffer => l10n.pointsTypeGroupOffer,
  PointItemType.avatar => l10n.pointsTypeAvatar,
  PointItemType.name => l10n.pointsTypeName,
  PointItemType.cover => l10n.pointsTypeCover,
  PointItemType.title => l10n.pointsTypeTitle,
  PointItemType.postHighlight => l10n.pointsTypePostHighlight,
  _ => type,
};

IconData pointItemTypeIcon(String type) => switch (type) {
  PointsSection.groupOffer => ForumIcons.groupOffer,
  PointItemType.avatar => ForumIcons.avatarDecoration,
  PointItemType.name => ForumIcons.nameDecoration,
  PointItemType.cover => ForumIcons.coverDecoration,
  PointItemType.title => ForumIcons.titleDecoration,
  PointItemType.postHighlight => ForumIcons.postHighlight,
  _ => FluentIcons.tag_24_regular,
};

/// 把后端错误码翻译为用户可读文案。
String pointErrorMessage(AppLocalizations l10n, String code) => switch (code) {
  'insufficient_balance' => l10n.pointsErrInsufficientBalance,
  'sold_out' => l10n.pointsErrSoldOut,
  'expired' => l10n.pointsErrExpired,
  'not_yet_available' => l10n.pointsErrNotYetAvailable,
  'group_restricted' => l10n.pointsErrGroupRestricted,
  'disabled' => l10n.pointsErrDisabled,
  'item_equipped' => l10n.pointsErrItemEquipped,
  'not_owned' => l10n.pointsErrNotOwned,
  'cannot_trade_with_self' => l10n.pointsErrCannotTradeWithSelf,
  'user_not_found' => l10n.pointsErrUserNotFound,
  'duplicate_with_other_side' => l10n.pointsErrDuplicateItem,
  'too_many' => l10n.pointsErrTooMany,
  'trade_exists' => l10n.pointsErrTradeExists,
  'network' => l10n.pointsNetworkErrorTips,
  'unauthorized' => l10n.pointsLoginRequiredTips,
  'extension_unavailable' => l10n.pointsExtensionMissingTips,
  _ => l10n.pointsErrUnknown,
};
