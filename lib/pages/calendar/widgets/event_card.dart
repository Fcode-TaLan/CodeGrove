/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/discussion_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/calendar/event_detail_page.dart';
import 'package:codegrove/pages/calendar/widgets/calendar_colors.dart';
import 'package:codegrove/pages/post_detail/view.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/widgets/forum/forum_user_avatar.dart';

/// 日历事件卡片。
///
/// 左侧为分类 / 事件颜色条，主体显示标题、时间、地点、作者。
/// 点击卡片进入 [CalendarEventDetailPage]；卡片右下角保留两个快捷入口：
/// 关联讨论（有 `discussionId` 时）与外链（有 `url` 时）。
class CalendarEventCard extends StatelessWidget {
  const CalendarEventCard({
    super.key,
    required this.event,
    this.category,
    this.compact = false,
  });

  final CalendarEvent event;
  final CalendarCategory? category;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final accent = CalendarColors.resolve(
      context,
      eventColor: event.color,
      categoryColor: category?.color ?? '',
    );

    final timeText = _formatTime(locale);
    final metaParts = <String>[
      if (timeText.isNotEmpty) timeText,
      if (event.location.trim().isNotEmpty) event.location.trim(),
    ];
    final categoryName = category?.name.trim() ?? '';
    final hasDiscussion = event.discussionId != null;
    final hasUrl = event.url.trim().isNotEmpty;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(context),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: accent),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    FUITokens.gap12,
                    compact ? FUITokens.gap8 : FUITokens.gap12,
                    FUITokens.gap8,
                    compact ? FUITokens.gap8 : FUITokens.gap12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 标题行
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              event.title.isEmpty
                                  ? l10n.calendarUntitledEvent
                                  : event.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          if (categoryName.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(
                                left: FUITokens.gap8,
                              ),
                              child: _CategoryTag(
                                label: categoryName,
                                color: accent,
                              ),
                            ),
                        ],
                      ),
                      // 描述（非紧凑模式）
                      if (!compact && event.description.trim().isNotEmpty) ...[
                        const SizedBox(height: FUITokens.gap4),
                        Text(
                          event.description.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.textSecondary),
                        ),
                      ],
                      // 时间 / 地点
                      if (metaParts.isNotEmpty) ...[
                        const SizedBox(height: FUITokens.gap8),
                        Row(
                          children: [
                            Icon(
                              FluentIcons.clock_16_regular,
                              size: 14,
                              color: colors.textTertiary,
                            ),
                            const SizedBox(width: FUITokens.gap4),
                            Expanded(
                              child: Text(
                                metaParts.join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: colors.textTertiary),
                              ),
                            ),
                          ],
                        ),
                      ],
                      // 作者 + 快捷操作
                      const SizedBox(height: FUITokens.gap8),
                      Row(
                        children: [
                          if (event.authorLabel.isNotEmpty) ...[
                            ForumUserAvatar(
                              name: event.authorLabel,
                              avatarUrl: event.avatarUrl,
                              size: 20,
                            ),
                            const SizedBox(width: FUITokens.gap4),
                            Flexible(
                              child: Text(
                                event.authorLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(color: colors.textSecondary),
                              ),
                            ),
                          ],
                          if (event.rsvpCount > 0) ...[
                            const SizedBox(width: FUITokens.gap8),
                            Icon(
                              FluentIcons.people_16_regular,
                              size: 14,
                              color: colors.textTertiary,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '${event.rsvpCount}',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: colors.textTertiary),
                            ),
                          ],
                          const Spacer(),
                          if (hasDiscussion)
                            FUIIconButton(
                              icon: ForumIcons.comments,
                              variant: FUIIconButtonVariant.ghost,
                              size: 28,
                              iconSize: FUITokens.iconSm,
                              tooltip: l10n.calendarEventOpenDiscussion,
                              onPressed: () =>
                                  _openDiscussion(context, event.discussionId!),
                            ),
                          if (hasUrl)
                            FUIIconButton(
                              icon: FUIIcons.open,
                              variant: FUIIconButtonVariant.ghost,
                              size: 28,
                              iconSize: FUITokens.iconSm,
                              tooltip: l10n.calendarOpenLink,
                              onPressed: () => _openUrl(context, event.url),
                            ),
                          Icon(
                            FUIIcons.chevronRight,
                            size: FUITokens.iconSm,
                            color: colors.textTertiary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDetail(BuildContext context) {
    FuiNavigation.openDetail(
      context,
      builder: (_) => CalendarEventDetailPage(event: event, category: category),
    );
  }

  String _formatTime(String locale) {
    final s = event.localStart;
    final e = event.end.toLocal();
    if (event.allDay) {
      final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
      // 全天事件的 end 通常是「次日 00:00」，显示时减一天。
      final displayEnd = e.subtract(const Duration(days: 1));
      if (sameDay || !displayEnd.isAfter(s)) {
        return DateFormat.MMMd(locale).format(s);
      }
      return '${DateFormat.MMMd(locale).format(s)} – ${DateFormat.MMMd(locale).format(displayEnd)}';
    }
    final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
    final startText =
        '${DateFormat.MMMd(locale).format(s)} ${DateFormat.jm(locale).format(s)}';
    if (!sameDay) {
      return '$startText – ${DateFormat.MMMd(locale).format(e)} ${DateFormat.jm(locale).format(e)}';
    }
    return '$startText – ${DateFormat.jm(locale).format(e)}';
  }

  Future<void> _openDiscussion(BuildContext context, int discussionId) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final result = await getIt<DiscussionRepository>().getDiscussionById(
        discussionId.toString(),
      );
      final detail = result.data;
      if (detail == null) {
        SnackbarUtils.showMessage(msg: l10n.calendarOpenDiscussionFailed);
        return;
      }
      if (!context.mounted) return;
      FuiNavigation.openDetail(
        context,
        builder: (_) => PostPage(item: detail.toSummary(), embedded: true),
      );
    } catch (e, s) {
      LogUtil.errorE('[Calendar] open discussion $discussionId failed', e, s);
      if (!context.mounted) return;
      SnackbarUtils.showMessage(msg: l10n.calendarOpenDiscussionFailed);
    }
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    final l10n = AppLocalizations.of(context)!;
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      SnackbarUtils.showMessage(msg: l10n.calendarOpenLinkFailed);
    }
  }
}

/// 带自定义颜色的分类标签（[FUITag] 只支持固定变体）。
class _CategoryTag extends StatelessWidget {
  const _CategoryTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(FUITokens.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
