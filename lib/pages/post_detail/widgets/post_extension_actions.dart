/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/model/posts.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/post_detail/widgets/reaction_picker_sheet.dart';
import 'package:codegrove/widgets/forum/forum_post_card.dart';
import 'package:fin_ui/fin_ui.dart';

/// 帖子扩展操作的共享 UI（fof-reactions / fof-best-answer / flarum-approval / flarum-flags）。
///
/// 主帖与回复共用：反应摘要条、反应 / 举报 / 采纳 / 审核按钮、
/// 「最佳答案」「待审核」徽标。所有动作通过回调交给页面控制器执行，
/// 本文件不持有任何状态。
class PostExtensionActions {
  const PostExtensionActions._();

  /// 作者行右侧的徽标：最佳答案（绿）、待审核（黄）。
  static List<Widget> headerBadges(
    BuildContext context,
    PostInfo post, {
    bool showBestAnswer = true,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return [
      if (showBestAnswer && post.isBestAnswer)
        FUITag(
          label: l10n.postBestAnswerBadge,
          icon: ForumIcons.bestAnswerFilled,
          variant: FUITagVariant.success,
        ),
      if (post.isPendingApproval)
        FUITag(
          label: l10n.postPendingApprovalBadge,
          icon: ForumIcons.pending,
          variant: FUITagVariant.warning,
        ),
    ];
  }

  /// 操作栏追加项：反应摘要 + 反应按钮 + 采纳 + 审核 + 举报。
  ///
  /// [onReact] 传 null 表示不显示反应入口；[onApprove] / [onToggleBestAnswer] /
  /// [onFlag] 同理。按钮的 loading 由 [busy] 统一控制。
  static List<Widget> actions(
    BuildContext context, {
    required PostInfo post,
    required ForumExtensionFlags extensions,
    required bool busy,
    VoidCallback? onReact,
    VoidCallback? onToggleBestAnswer,
    VoidCallback? onApprove,
    VoidCallback? onFlag,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final showReactions = extensions.hasReactions && onReact != null;

    return [
      if (showReactions && post.reactionTotal > 0)
        _ReactionSummary(post: post, extensions: extensions, onTap: onReact),
      if (showReactions)
        ForumPostActionButton(
          icon: post.userReaction != null
              ? ForumIcons.reactionFilled
              : ForumIcons.reaction,
          label: l10n.postActionReact,
          active: post.userReaction != null,
          loading: busy,
          onPressed: busy ? null : onReact,
        ),
      if (onToggleBestAnswer != null)
        ForumPostActionButton(
          icon: post.isBestAnswer
              ? ForumIcons.bestAnswerFilled
              : ForumIcons.bestAnswer,
          label: post.isBestAnswer
              ? l10n.postActionUnsetBestAnswer
              : l10n.postActionSetBestAnswer,
          active: post.isBestAnswer,
          loading: busy,
          onPressed: busy ? null : onToggleBestAnswer,
        ),
      if (onApprove != null)
        ForumPostActionButton(
          icon: ForumIcons.approve,
          label: l10n.postActionApprove,
          loading: busy,
          onPressed: busy ? null : onApprove,
        ),
      if (onFlag != null)
        ForumPostActionButton(
          icon: ForumIcons.flag,
          label: l10n.postActionFlag,
          onPressed: busy ? null : onFlag,
        ),
    ];
  }

  /// 打开反应选择器，返回用户选择：
  /// reaction id → 切换；`''` → 取消；`null` → 关闭不做操作。
  static Future<String?> pickReaction(
    BuildContext context, {
    required PostInfo post,
    required ForumExtensionFlags extensions,
  }) {
    return ReactionPickerSheet.show(
      context,
      reactions: extensions.reactions,
      counts: post.reactionCounts,
      selectedId: post.userReaction,
    );
  }
}

/// 操作栏中的反应摘要：最多显示前 3 个有计数的反应（emoji + 数量），
/// 超出部分折叠为「+N」。点击整个摘要等同于点击反应按钮。
class _ReactionSummary extends StatelessWidget {
  const _ReactionSummary({
    required this.post,
    required this.extensions,
    required this.onTap,
  });

  final PostInfo post;
  final ForumExtensionFlags extensions;
  final VoidCallback onTap;

  static const int _maxVisible = 3;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final entries = <(ReactionInfo?, String, int)>[];
    for (final entry in post.reactionCounts.entries) {
      if (entry.value <= 0) continue;
      final info = extensions.reaction(entry.key);
      entries.add((
        info,
        info?.display ?? info?.identifier ?? entry.key,
        entry.value,
      ));
    }
    entries.sort((a, b) => b.$3.compareTo(a.$3));
    if (entries.isEmpty) return const SizedBox.shrink();

    final visible = entries.take(_maxVisible).toList(growable: false);
    final hidden = entries.length - visible.length;

    return Tooltip(
      message: AppLocalizations.of(context)!.postActionReact,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FUITokens.radiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FUITokens.gap6,
              vertical: FUITokens.gap6,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(width: FUITokens.gap6),
                  _SummaryItem(
                    reaction: visible[i].$1,
                    fallbackLabel: visible[i].$2,
                    count: visible[i].$3,
                    selected:
                        visible[i].$1 != null &&
                        visible[i].$1!.id == post.userReaction,
                  ),
                ],
                if (hidden > 0) ...[
                  const SizedBox(width: FUITokens.gap4),
                  Text(
                    '+$hidden',
                    style: TextStyle(
                      color: colors.textTertiary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.reaction,
    required this.fallbackLabel,
    required this.count,
    required this.selected,
  });

  final ReactionInfo? reaction;
  final String fallbackLabel;
  final int count;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = selected ? colors.primary : colors.textSecondary;
    final info = reaction;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: selected ? colors.primarySoft : colors.surfaceAlt,
        borderRadius: BorderRadius.circular(FUITokens.radiusFull),
        border: Border.all(
          color: selected
              ? colors.primary.withValues(alpha: 0.3)
              : colors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (info != null && info.isEmoji)
            Text(
              _emojiFor(info.identifier),
              style: const TextStyle(fontSize: 13, height: 1.1),
            )
          else
            Icon(ForumIcons.reaction, size: 13, color: fg),
          const SizedBox(width: 3),
          Text(
            '$count',
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  static String _emojiFor(String identifier) {
    // 与 ReactionPickerSheet 共用同一映射；未知 identifier 原样输出。
    return ReactionGlyph.emojiFor(identifier);
  }
}
