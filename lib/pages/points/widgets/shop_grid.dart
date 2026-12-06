/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/points/controller.dart';
import 'package:codegrove/pages/points/decoration_preview.dart';
import 'package:codegrove/pages/points/view.dart';
import 'package:codegrove/widgets/forum/forum_coin_icon.dart';
import 'package:fin_ui/fin_ui.dart';

/// 商店物品网格（两列）。
class PointsShopGrid extends StatelessWidget {
  const PointsShopGrid({
    super.key,
    required this.items,
    required this.controller,
    required this.l10n,
  });

  final List<PointShopItem> items;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        ForumLayout.edge,
        ForumLayout.sectionGap,
        ForumLayout.edge,
        0,
      ),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: ForumLayout.sectionGap,
          crossAxisSpacing: ForumLayout.sectionGap,
          // 卡片内容高度 ≈ 24(内边距) + 预览 72 + 8 + 名称 20 + 2 + 副标题 17
          // + 价格行 20 + 8 + 小按钮 34 = 205；留出余量避免 Windows 上字体
          // 度量差异导致 BOTTOM OVERFLOWED。
          mainAxisExtent: 212,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) => _ShopItemCard(
            item: items[i],
            controller: controller,
            l10n: l10n,
          ),
          childCount: items.length,
        ),
      ),
    );
  }
}

class _ShopItemCard extends StatelessWidget {
  const _ShopItemCard({
    required this.item,
    required this.controller,
    required this.l10n,
  });

  final PointShopItem item;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final owned = controller.owns(item.type, item.id);
    final equipped = controller.isEquipped(item.type, item.id);
    final pending = controller.isPending('claim:${item.type}:${item.id}');
    final balance = controller.balance.value?.balance ?? 0;
    final canAfford = balance >= item.price;
    final unavailable = !item.isAvailable || item.isSoldOut || !item.isCurrentlyAvailable;
    final canClaim = controller.flags.canClaim && !unavailable;

    return FUISurface(
      padding: const EdgeInsets.all(FUITokens.gap12),
      onTap: () => _showDetail(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 72,
            width: double.infinity,
            child: Center(
              child: DecorationPreview(
                item: item,
                avatarUrl: controller.myAvatarUrl,
                compact: true,
              ),
            ),
          ),
          const SizedBox(height: FUITokens.gap8),
          Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: FUITokens.gap2),
          Text(
            _subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.textTertiary, fontSize: 12),
          ),
          const Spacer(),
          Row(
            children: [
              const ForumCoinIcon(size: 14),
              const SizedBox(width: FUITokens.gap4),
              Text(
                '${item.price}',
                style: TextStyle(
                  color: canAfford ? colors.textPrimary : colors.danger,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              if (equipped)
                FUITag(label: l10n.pointsEquipped, variant: FUITagVariant.primary)
              else if (owned)
                FUITag(label: l10n.pointsOwned, variant: FUITagVariant.success)
              else if (item.isSoldOut)
                FUITag(label: l10n.pointsSoldOut, variant: FUITagVariant.neutral)
              else if (!item.isCurrentlyAvailable)
                FUITag(label: l10n.pointsUnavailable, variant: FUITagVariant.neutral),
            ],
          ),
          const SizedBox(height: FUITokens.gap8),
          SizedBox(
            width: double.infinity,
            child: FUIButton(
              label: owned ? l10n.pointsEquipAction : l10n.pointsBuyAction,
              small: true,
              loading: pending,
              variant: owned ? FUIButtonVariant.secondary : FUIButtonVariant.primary,
              onPressed: !canClaim && !owned
                  ? null
                  : () => owned ? _equip(context) : _confirmPurchase(context),
            ),
          ),
        ],
      ),
    );
  }

  String get _subtitle {
    final desc = item.description.trim();
    if (desc.isNotEmpty) return desc;
    final remaining = item.remainingStock;
    if (remaining != null && remaining >= 0) {
      return l10n.pointsStockRemaining(remaining);
    }
    return pointItemTypeLabel(l10n, item.type);
  }

  Future<void> _equip(BuildContext context) async {
    final err = await controller.equip(item);
    if (!context.mounted) return;
    _showResult(context, err, successText: l10n.pointsEquipSuccess);
  }

  Future<void> _confirmPurchase(BuildContext context) async {
    final balance = controller.balance.value?.balance ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => FUIDialog(
        title: l10n.pointsBuyConfirmTitle,
        icon: ForumIcons.cart,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: DecorationPreview(
                item: item,
                avatarUrl: controller.myAvatarUrl,
              ),
            ),
            const SizedBox(height: FUITokens.gap12),
            Text(
              item.name,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: FUITokens.gap8),
            _PriceRow(
              label: l10n.pointsPrice,
              value: '${item.price}',
            ),
            _PriceRow(
              label: l10n.pointsBalanceAfter,
              value: '${balance - item.price}',
              negative: balance < item.price,
            ),
            if (balance < item.price) ...[
              const SizedBox(height: FUITokens.gap8),
              Text(
                l10n.pointsErrInsufficientBalance,
                style: TextStyle(color: context.colors.danger, fontSize: 13),
              ),
            ],
          ],
        ),
        actions: [
          FUIButton(
            label: l10n.commonActionCancel,
            variant: FUIButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          FUIButton(
            label: l10n.pointsBuyAction,
            onPressed: balance < item.price
                ? null
                : () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final err = await controller.claim(item);
    if (!context.mounted) return;
    _showResult(context, err, successText: l10n.pointsBuySuccess);
  }

  void _showDetail(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => _ItemDetailSheet(
        item: item,
        controller: controller,
        l10n: l10n,
      ),
    );
  }

  void _showResult(BuildContext context, String? err, {required String successText}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(err == null ? successText : pointErrorMessage(l10n, err)),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.negative = false,
  });

  final String label;
  final String value;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FUITokens.gap2),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: colors.textSecondary, fontSize: 13)),
          const Spacer(),
          const ForumCoinIcon(size: 14),
          const SizedBox(width: FUITokens.gap4),
          Text(
            value,
            style: TextStyle(
              color: negative ? colors.danger : colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 物品详情底部弹层：大预览 + 描述 + 可用时间 + 限购信息。
class _ItemDetailSheet extends StatelessWidget {
  const _ItemDetailSheet({
    required this.item,
    required this.controller,
    required this.l10n,
  });

  final PointShopItem item;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final owned = controller.owns(item.type, item.id);
    final remaining = item.remainingStock;
    final rows = <Widget>[
      if (item.description.trim().isNotEmpty)
        _DetailRow(icon: FluentIcons.info_24_regular, text: item.description.trim()),
      if (item.availableFrom != null)
        _DetailRow(
          icon: FluentIcons.calendar_24_regular,
          text: l10n.pointsAvailableFrom(_fmtDate(item.availableFrom!)),
        ),
      if (item.availableUntil != null)
        _DetailRow(
          icon: FluentIcons.calendar_clock_24_regular,
          text: l10n.pointsAvailableUntil(_fmtDate(item.availableUntil!)),
        ),
      if (item.maxClaims != null)
        _DetailRow(
          icon: FluentIcons.people_24_regular,
          text: l10n.pointsClaimCount(item.claimCount, item.maxClaims!),
        ),
      if (remaining != null && remaining >= 0)
        _DetailRow(
          icon: FluentIcons.box_24_regular,
          text: l10n.pointsStockRemaining(remaining),
        ),
      if (item.allowedGroupIds.isNotEmpty)
        _DetailRow(
          icon: FluentIcons.lock_closed_24_regular,
          text: l10n.pointsGroupRestricted,
        ),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FUITokens.gap16,
          0,
          FUITokens.gap16,
          FUITokens.gap16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: DecorationPreview(
                item: item,
                avatarUrl: controller.myAvatarUrl,
              ),
            ),
            const SizedBox(height: FUITokens.gap12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const ForumCoinIcon(size: 16),
                const SizedBox(width: FUITokens.gap4),
                Text(
                  '${item.price}',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (rows.isNotEmpty) ...[
              const SizedBox(height: FUITokens.gap12),
              ...rows,
            ],
            const SizedBox(height: FUITokens.gap16),
            SizedBox(
              width: double.infinity,
              child: FUIButton(
                label: owned ? l10n.pointsEquipAction : l10n.pointsBuyAction,
                variant: owned ? FUIButtonVariant.secondary : FUIButtonVariant.primary,
                onPressed: () {
                  Navigator.of(context).pop();
                  // 弹层关闭后由卡片按钮处理具体逻辑；这里直接复用卡片逻辑不便，
                  // 因此仅关闭弹层，用户点击卡片上的按钮操作。
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FUITokens.gap4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: colors.textTertiary),
          const SizedBox(width: FUITokens.gap8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: colors.textSecondary, fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 用户组优惠
// ═══════════════════════════════════════════════════════════════════════════

/// 用户组优惠列表：达到积分门槛自动升级，或用积分直接购买。
class PointsGroupOfferList extends StatelessWidget {
  const PointsGroupOfferList({
    super.key,
    required this.offers,
    required this.controller,
    required this.l10n,
  });

  final List<PointGroupOffer> offers;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: ForumLayout.sectionGap),
        for (var i = 0; i < offers.length; i++) ...[
          if (i > 0) const SizedBox(height: ForumLayout.sectionGap),
          _GroupOfferCard(offer: offers[i], controller: controller, l10n: l10n),
        ],
      ],
    );
  }
}

class _GroupOfferCard extends StatelessWidget {
  const _GroupOfferCard({
    required this.offer,
    required this.controller,
    required this.l10n,
  });

  final PointGroupOffer offer;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final colorValue = offer.parsedColorValue;
    final groupColor = colorValue != null ? Color(colorValue) : colors.primary;
    final pending = controller.isPending('tier:${offer.id}');
    final balance = controller.balance.value?.balance ?? 0;
    final lifetime = controller.balance.value?.lifetime ?? 0;
    final canAfford = balance >= offer.price;
    final progress = offer.pointsRequired > 0
        ? (lifetime / offer.pointsRequired).clamp(0.0, 1.0)
        : 0.0;

    return FUISurface(
      padding: const EdgeInsets.all(FUITokens.gap16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: groupColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(FUITokens.radiusMd),
                ),
                child: Icon(ForumIcons.groupOffer, size: 20, color: groupColor),
              ),
              const SizedBox(width: FUITokens.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.groupName,
                      style: TextStyle(
                        color: groupColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (offer.isAuto && offer.pointsRequired > 0)
                      Text(
                        l10n.pointsTierAutoAt(offer.pointsRequired),
                        style: TextStyle(color: colors.textTertiary, fontSize: 12),
                      ),
                  ],
                ),
              ),
              if (offer.isPurchasable)
                FUIButton(
                  label: l10n.pointsBuyAction,
                  small: true,
                  loading: pending,
                  onPressed: canAfford ? () => _confirmPurchase(context) : null,
                ),
            ],
          ),
          if (offer.isAuto && offer.pointsRequired > 0) ...[
            const SizedBox(height: FUITokens.gap12),
            FUIProgressBar(value: progress),
            const SizedBox(height: FUITokens.gap4),
            Text(
              l10n.pointsTierProgress(lifetime, offer.pointsRequired),
              style: TextStyle(color: colors.textTertiary, fontSize: 12),
            ),
          ],
          if (offer.isPurchasable) ...[
            const SizedBox(height: FUITokens.gap8),
            Row(
              children: [
                const ForumCoinIcon(size: 14),
                const SizedBox(width: FUITokens.gap4),
                Text(
                  '${offer.price}',
                  style: TextStyle(
                    color: canAfford ? colors.textPrimary : colors.danger,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmPurchase(BuildContext context) async {
    final balance = controller.balance.value?.balance ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => FUIDialog(
        title: l10n.pointsTierConfirmTitle,
        icon: ForumIcons.groupOffer,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.pointsTierConfirmBody(offer.groupName),
              style: TextStyle(color: context.colors.textPrimary, fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: FUITokens.gap12),
            _PriceRow(label: l10n.pointsPrice, value: '${offer.price}'),
            _PriceRow(
              label: l10n.pointsBalanceAfter,
              value: '${balance - offer.price}',
              negative: balance < offer.price,
            ),
          ],
        ),
        actions: [
          FUIButton(
            label: l10n.commonActionCancel,
            variant: FUIButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          FUIButton(
            label: l10n.pointsBuyAction,
            onPressed: balance < offer.price ? null : () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final err = await controller.claimGroupOffer(offer);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(err == null ? l10n.pointsTierBuySuccess : pointErrorMessage(l10n, err)),
      ),
    );
  }
}
