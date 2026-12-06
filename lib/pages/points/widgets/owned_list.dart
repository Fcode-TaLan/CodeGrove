/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/points/controller.dart';
import 'package:codegrove/pages/points/decoration_preview.dart';
import 'package:codegrove/pages/points/view.dart';
import 'package:fin_ui/fin_ui.dart';

/// 「我的物品」列表：已拥有的装饰 + 装备 / 卸下操作。
class PointsOwnedList extends StatelessWidget {
  const PointsOwnedList({
    super.key,
    required this.items,
    required this.controller,
    required this.l10n,
  });

  final List<OwnedPointItem> items;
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
      sliver: SliverList.separated(
        itemCount: items.length,
        separatorBuilder: (_, _) =>
            const SizedBox(height: ForumLayout.sectionGap),
        itemBuilder: (context, i) => _OwnedItemCard(
          owned: items[i],
          controller: controller,
          l10n: l10n,
        ),
      ),
    );
  }
}

class _OwnedItemCard extends StatelessWidget {
  const _OwnedItemCard({
    required this.owned,
    required this.controller,
    required this.l10n,
  });

  final OwnedPointItem owned;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final item = owned.item;
    final equipped = controller.isEquipped(item.type, item.id);
    final equipKey = 'equip:${item.type}:${item.id}';
    final unequipKey = 'unequip:${item.type}';
    final pending = controller.isPending(equipKey) ||
        (equipped && controller.isPending(unequipKey));

    return FUISurface(
      padding: const EdgeInsets.all(FUITokens.gap12),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 64,
            child: Center(
              child: DecorationPreview(
                item: item,
                avatarUrl: controller.myAvatarUrl,
                compact: true,
              ),
            ),
          ),
          const SizedBox(width: FUITokens.gap12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (owned.quantity > 1) ...[
                      const SizedBox(width: FUITokens.gap6),
                      FUITag(
                        label: '×${owned.quantity}',
                        variant: FUITagVariant.neutral,
                      ),
                    ],
                    if (equipped) ...[
                      const SizedBox(width: FUITokens.gap6),
                      FUITag(
                        label: l10n.pointsEquipped,
                        variant: FUITagVariant.primary,
                      ),
                    ],
                  ],
                ),
                if (item.description.trim().isNotEmpty) ...[
                  const SizedBox(height: FUITokens.gap2),
                  Text(
                    item.description.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textTertiary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: FUITokens.gap8),
          if (equipped)
            FUIButton(
              label: l10n.pointsUnequipAction,
              small: true,
              loading: pending,
              variant: FUIButtonVariant.ghost,
              onPressed: () => _unequip(context),
            )
          else
            FUIButton(
              label: l10n.pointsEquipAction,
              small: true,
              loading: pending,
              variant: FUIButtonVariant.secondary,
              onPressed: () => _equip(context),
            ),
        ],
      ),
    );
  }

  Future<void> _equip(BuildContext context) async {
    final err = await controller.equip(owned.item);
    if (!context.mounted) return;
    _showResult(context, err, successText: l10n.pointsEquipSuccess);
  }

  Future<void> _unequip(BuildContext context) async {
    final err = await controller.unequip(owned.item.type);
    if (!context.mounted) return;
    _showResult(context, err, successText: l10n.pointsUnequipSuccess);
  }

  void _showResult(
    BuildContext context,
    String? err, {
    required String successText,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          err == null ? successText : pointErrorMessage(l10n, err),
        ),
      ),
    );
  }
}

/// 「我的物品」顶部的已装备概览条（可选）。
class PointsEquippedStrip extends StatelessWidget {
  const PointsEquippedStrip({
    super.key,
    required this.equipped,
    required this.catalog,
    required this.l10n,
  });

  final PointEquipped equipped;
  final PointShopCatalog catalog;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final entries = <(String, PointShopItem?)>[];
    for (final type in PointItemType.all) {
      final id = equipped.idFor(type);
      entries.add((type, id == null ? null : catalog.findItem(type, id)));
    }
    final hasAny = entries.any((e) => e.$2 != null);
    if (!hasAny) return const SizedBox.shrink();

    return FUISurface(
      padding: const EdgeInsets.all(FUITokens.gap12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.pointsEquippedSection,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: FUITokens.gap8),
          Wrap(
            spacing: FUITokens.gap8,
            runSpacing: FUITokens.gap8,
            children: [
              for (final (type, item) in entries)
                if (item != null)
                  FUITag(
                    icon: pointItemTypeIcon(type),
                    label: item.name,
                    variant: FUITagVariant.primary,
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
