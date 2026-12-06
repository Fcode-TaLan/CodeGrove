/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/points/decoration_preview.dart';
import 'package:codegrove/widgets/forum/forum_coin_icon.dart';
import 'package:fin_ui/fin_ui.dart';

/// 积分余额卡片：大号金币图标 + 可用积分 + 累计积分 + 当前头衔 / 名称样式。
class PointsBalanceCard extends StatelessWidget {
  const PointsBalanceCard({
    super.key,
    required this.balance,
    required this.lifetime,
    required this.equipped,
    required this.avatarUrl,
    required this.catalog,
    this.ownedTotal = 0,
  });

  final int balance;
  final int lifetime;
  final PointEquipped equipped;

  /// 保留以兼容调用方；余额卡不再展示头像。
  final String avatarUrl;
  final PointShopCatalog catalog;

  /// 已拥有物品总数（由父级从 [PointBalance] 计算）。
  final int ownedTotal;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    final nameItem = _find(PointItemType.name, equipped.nameId);
    final titleItem = _find(PointItemType.title, equipped.titleId);

    return FUISurface(
      padding: const EdgeInsets.all(FUITokens.gap16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ForumCoinIcon(size: ForumCoinIcon.large),
              const SizedBox(width: FUITokens.gap16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (nameItem != null)
                      NameDecorationPreview(
                        item: nameItem,
                        text: l10n.pointsMyNameStyle,
                        fontSize: 16,
                      )
                    else
                      Text(
                        l10n.pointsBalanceTitle,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    const SizedBox(height: FUITokens.gap4),
                    Text(
                      _format(balance),
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                        letterSpacing: -0.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (titleItem != null) ...[
                      const SizedBox(height: FUITokens.gap6),
                      TitleDecorationPreview(item: titleItem, compact: true),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap12),
          Divider(height: 1, color: colors.border),
          const SizedBox(height: FUITokens.gap12),
          Row(
            children: [
              _Stat(
                icon: FluentIcons.history_24_regular,
                label: l10n.pointsLifetime,
                value: _format(lifetime),
              ),
              const SizedBox(width: FUITokens.gap24),
              _Stat(
                icon: FluentIcons.backpack_24_regular,
                label: l10n.pointsOwnedCount,
                value: _format(ownedTotal),
              ),
            ],
          ),
        ],
      ),
    );
  }

  PointShopItem? _find(String type, int? id) =>
      id == null ? null : catalog.findItem(type, id);

  static String _format(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: colors.textTertiary),
        const SizedBox(width: FUITokens.gap6),
        Text(
          label,
          style: TextStyle(color: colors.textSecondary, fontSize: 13),
        ),
        const SizedBox(width: FUITokens.gap6),
        Text(
          value,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
