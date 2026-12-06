/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/utils/fa_icon_mapper.dart';

/// 「如何获取积分」卡片：列出当前生效的积分规则与管理员补充说明。
class PointsEarningRulesCard extends StatelessWidget {
  const PointsEarningRulesCard({super.key, required this.rules});

  final PointEarningRules rules;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    final active = rules.activeRules;
    final note = rules.adminNote.trim();

    return FUISurface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FUITokens.gap16,
              FUITokens.gap12,
              FUITokens.gap16,
              FUITokens.gap8,
            ),
            child: Row(
              children: [
                Icon(ForumIcons.gift, size: 18, color: colors.primary),
                const SizedBox(width: FUITokens.gap8),
                Text(
                  l10n.pointsHowToEarn,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (!rules.systemEnabled)
            _Notice(text: l10n.pointsSystemDisabled)
          else if (!rules.autoAwardsEnabled)
            _Notice(text: l10n.pointsAutoAwardsDisabled)
          else if (active.isEmpty && note.isEmpty)
            _Notice(text: l10n.pointsNoEarningRules),
          for (final rule in active)
            _RuleRow(
              icon: _iconFor(rule),
              label: _labelFor(l10n, rule.key),
              points: rule.points,
            ),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FUITokens.gap16,
                FUITokens.gap8,
                FUITokens.gap16,
                FUITokens.gap12,
              ),
              child: Text(
                note,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            )
          else
            const SizedBox(height: FUITokens.gap8),
        ],
      ),
    );
  }

  /// 服务端下发的 FontAwesome 图标优先，未配置时按规则 key 用本地兜底。
  static IconData _iconFor(PointEarningRule rule) {
    return FaIconMapper.resolve(rule.icon) ?? _fallbackIconFor(rule.key);
  }

  static IconData _fallbackIconFor(String key) => switch (key) {
    'discussion' => FluentIcons.chat_24_regular,
    'post' => ForumIcons.reply,
    'daily_login' => FluentIcons.calendar_checkmark_24_regular,
    'registration' => FluentIcons.person_add_24_regular,
    'like_received' => ForumIcons.likeFilled,
    'like_given' => ForumIcons.like,
    _ => ForumIcons.points,
  };

  static String _labelFor(AppLocalizations l10n, String key) => switch (key) {
    'discussion' => l10n.pointsRuleDiscussion,
    'post' => l10n.pointsRulePost,
    'daily_login' => l10n.pointsRuleDailyLogin,
    'registration' => l10n.pointsRuleRegistration,
    'like_received' => l10n.pointsRuleLikeReceived,
    'like_given' => l10n.pointsRuleLikeGiven,
    _ => key,
  };
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.icon,
    required this.label,
    required this.points,
  });

  final IconData icon;
  final String label;
  final int? points;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FUITokens.gap16,
        vertical: FUITokens.gap8,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: BorderRadius.circular(FUITokens.radiusSm),
            ),
            child: Icon(icon, size: 18, color: colors.primary),
          ),
          const SizedBox(width: FUITokens.gap12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: colors.textPrimary, fontSize: 14),
            ),
          ),
          Text(
            '+$points',
            style: TextStyle(
              color: colors.success,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FUITokens.gap16,
        0,
        FUITokens.gap16,
        FUITokens.gap8,
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colors.textTertiary,
          fontSize: 13,
          height: 1.4,
        ),
      ),
    );
  }
}
