/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:fin_ui/fin_ui.dart';

/// 反应选择器（fof-reactions）。
///
/// 列出论坛启用的全部反应，当前用户已选的反应高亮；再次点击已选反应表示取消。
/// 通过 [Navigator.pop] 返回：
/// - 选中的 reaction id（字符串）→ 切换到该反应；
/// - 空字符串 `''` → 取消当前反应；
/// - `null` → 用户直接关闭弹窗，不做任何操作。
class ReactionPickerSheet extends StatelessWidget {
  const ReactionPickerSheet({
    super.key,
    required this.reactions,
    required this.counts,
    this.selectedId,
  });

  final List<ReactionInfo> reactions;

  /// 各反应计数，以 reaction id 为键。
  final Map<String, int> counts;
  final String? selectedId;

  /// 以底部弹窗形式展示，返回用户选择（见类注释）。
  static Future<String?> show(
    BuildContext context, {
    required List<ReactionInfo> reactions,
    required Map<String, int> counts,
    String? selectedId,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ReactionPickerSheet(
        reactions: reactions,
        counts: counts,
        selectedId: selectedId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final enabled = [
      for (final reaction in reactions)
        if (reaction.enabled) reaction,
    ];
    final total = counts.values.fold<int>(0, (sum, v) => sum + v);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FUITokens.pagePadding,
          FUITokens.gap4,
          FUITokens.pagePadding,
          FUITokens.gap12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.textTertiary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: FUITokens.gap12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.postReactionPickerTitle,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (selectedId != null && selectedId!.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pop(''),
                    icon: Icon(FUIIcons.close, size: FUITokens.iconSm),
                    label: Text(l10n.postReactionRemove),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.textSecondary,
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: FUITokens.gap4),
            Text(
              total > 0
                  ? l10n.postReactionTotalCount(total)
                  : l10n.postReactionEmptyHint,
              style: TextStyle(color: colors.textTertiary, fontSize: 12),
            ),
            const SizedBox(height: FUITokens.gap12),
            if (enabled.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: FUITokens.gap16),
                child: Text(
                  l10n.postReactionUnavailable,
                  style: TextStyle(color: colors.textSecondary, fontSize: 13),
                ),
              )
            else
              Wrap(
                spacing: FUITokens.gap8,
                runSpacing: FUITokens.gap8,
                children: [
                  for (final reaction in enabled)
                    _ReactionChip(
                      reaction: reaction,
                      count: counts[reaction.id] ?? 0,
                      selected: reaction.id == selectedId,
                      onTap: () => Navigator.of(
                        context,
                      ).pop(reaction.id == selectedId ? '' : reaction.id),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({
    required this.reaction,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final ReactionInfo reaction;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = selected ? colors.primary : colors.textPrimary;
    final label = reaction.display.trim().isNotEmpty
        ? reaction.display
        : reaction.identifier;

    return Tooltip(
      message: label,
      child: Material(
        color: selected ? colors.primarySoft : colors.surfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FUITokens.radiusFull),
          side: BorderSide(
            color: selected
                ? colors.primary.withValues(alpha: 0.35)
                : colors.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FUITokens.radiusFull),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ReactionGlyph(reaction: reaction, size: 20, color: fg),
                const SizedBox(width: FUITokens.gap6),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (count > 0) ...[
                  const SizedBox(width: FUITokens.gap6),
                  Text(
                    '$count',
                    style: TextStyle(
                      color: selected ? colors.primary : colors.textTertiary,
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

/// 单个反应的图形：emoji 类型直接渲染 [ReactionInfo.identifier]，
/// icon 类型暂用占位图标（FontAwesome 图标名本项目不支持）。
class ReactionGlyph extends StatelessWidget {
  const ReactionGlyph({
    super.key,
    required this.reaction,
    required this.size,
    required this.color,
  });

  final ReactionInfo reaction;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (reaction.isEmoji) {
      final text = emojiFor(reaction.identifier);
      return SizedBox.square(
        dimension: size + 4,
        child: Center(
          child: Text(
            text,
            style: TextStyle(fontSize: size, height: 1, color: color),
          ),
        ),
      );
    }
    return Icon(ForumIcons.reaction, size: size, color: color);
  }

  /// fof-reactions 默认 emoji 集的 identifier → Unicode 映射。
  ///
  /// 未知的 identifier 原样返回（站长自定义的 emoji 可能本身就是 Unicode 字符）。
  static String emojiFor(String identifier) {
    final key = identifier.trim().toLowerCase();
    const known = <String, String>{
      'thumbsup': '👍',
      'thumbsdown': '👎',
      'heart': '❤️',
      'laugh': '😄',
      'open_mouth': '😮',
      'cry': '😢',
      'angry': '😡',
      'confused': '😕',
      'tada': '🎉',
      'clap': '👏',
      'eyes': '👀',
      'thinking': '🤔',
      'rocket': '🚀',
      'fire': '🔥',
      '100': '💯',
      'ok_hand': '👌',
      'pray': '🙏',
      'wave': '👋',
      'star': '⭐',
      'smile': '😊',
      'sob': '😭',
      'rofl': '🤣',
      'sunglasses': '😎',
      'astonished': '😲',
      'disappointed': '😞',
      'neutral_face': '😐',
      'wink': '😉',
      'grin': '😁',
      'joy': '😂',
      '+1': '👍',
      '-1': '👎',
    };
    return known[key] ?? identifier;
  }
}
