/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/discussion_repo.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/calendar/controller.dart';
import 'package:codegrove/pages/calendar/event_create_page.dart';
import 'package:codegrove/pages/calendar/widgets/calendar_colors.dart';
import 'package:codegrove/pages/calendar/widgets/rrule_text.dart';
import 'package:codegrove/pages/post_detail/view.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/shared_dialog.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/widgets/cached_network_image.dart';
import 'package:codegrove/widgets/content_view.dart';
import 'package:codegrove/widgets/forum/forum_user_avatar.dart';

/// 日历事件详情页（ernestdefoe-calendar）。
///
/// 展示单个事件的完整信息：封面、标题、状态、时间、地点、分类、
/// 组织者、描述、参与人数、关联讨论与外链；分类允许 RSVP 时显示
/// 「参加 / 感兴趣」按钮与参与人头像，有编辑权限时提供编辑 / 删除入口。
///
/// 从 [CalendarEventCard] 点击进入。页面通过 `Get.find` 复用日历页的
/// [CalendarController]（日历页始终在路由栈下方），RSVP / 删除后直接改写
/// 控制器里的快照，返回列表时无需重新请求。
class CalendarEventDetailPage extends StatefulWidget {
  const CalendarEventDetailPage({
    super.key,
    required this.event,
    this.category,
  });

  final CalendarEvent event;
  final CalendarCategory? category;

  @override
  State<CalendarEventDetailPage> createState() =>
      _CalendarEventDetailPageState();
}

class _CalendarEventDetailPageState extends State<CalendarEventDetailPage> {
  CalendarController? _controller;
  Worker? _snapshotWorker;

  /// 本地持有的最新事件（优先从控制器快照同步，其次用进入时传入的值）。
  late CalendarEvent _event = widget.event;

  /// 正在提交的 RSVP 状态（用于按钮 loading）；`_rsvpBusy` 表示任意一次。
  CalendarRsvpStatus? _pendingRsvp;
  bool _rsvpBusy = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<CalendarController>(tag: CalendarController.tag)) {
      final controller = Get.find<CalendarController>(
        tag: CalendarController.tag,
      );
      _controller = controller;
      // 以控制器快照为准（列表可能已经刷新过）。
      _event = controller.snapshot.value.eventByKey(widget.event.occurrenceKey) ??
          widget.event;
      _snapshotWorker = ever<CalendarSnapshot>(controller.snapshot, (snap) {
        final latest = snap.eventByKey(widget.event.occurrenceKey);
        if (latest != null && mounted && !_rsvpBusy) {
          setState(() => _event = latest);
        }
      });
    }
  }

  @override
  void dispose() {
    _snapshotWorker?.dispose();
    super.dispose();
  }

  CalendarCategory? get _category =>
      widget.category ?? _controller?.snapshot.value.categoryOf(_event.categoryId);

  Future<void> _rsvp(CalendarRsvpStatus? status) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = _controller;
    if (controller == null || _rsvpBusy) return;
    if (!controller.isAuthenticated) {
      SnackbarUtils.showMessage(msg: l10n.calendarRsvpLoginRequired);
      return;
    }
    // 再次点击当前状态 = 取消表态。
    final next = status == _event.myRsvp ? null : status;
    setState(() {
      _rsvpBusy = true;
      _pendingRsvp = status;
    });
    final error = await controller.rsvp(_event, next);
    if (!mounted) return;
    setState(() {
      _rsvpBusy = false;
      _pendingRsvp = null;
      final latest = controller.snapshot.value.eventByKey(_event.occurrenceKey);
      if (latest != null) _event = latest;
    });
    if (error != null) {
      SnackbarUtils.showError(msg: _rsvpErrorText(l10n, error));
    }
  }

  static String _rsvpErrorText(AppLocalizations l10n, RepoError error) {
    return switch (error.type) {
      RepoErrorType.forbidden || RepoErrorType.tokenExpired =>
        l10n.calendarRsvpLoginRequired,
      RepoErrorType.network || RepoErrorType.timeout =>
        l10n.calendarRsvpNetworkError,
      _ => l10n.calendarRsvpFailed,
    };
  }

  Future<void> _edit() async {
    final controller = _controller;
    if (controller == null) return;
    // openDetail 不返回结果，这里用与它相同的 FuiPageRoute 以拿到更新后的事件。
    final updated = await Navigator.of(context).push<CalendarEvent>(
      FuiPageRoute<CalendarEvent>(
        builder: (_) => FuiNavigationContent(
          child: CalendarEventCreatePage(
            controller: controller,
            editing: _event,
          ),
        ),
      ),
    );
    if (updated == null || !mounted) return;
    setState(() => _event = updated);
    await controller.applyUpdatedEvent(
      updated,
      fallbackKey: widget.event.occurrenceKey,
    );
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context)!;
    final controller = _controller;
    if (controller == null || _deleting) return;
    final confirmed = await SharedDialog.showConfirmDialog(
      context,
      title: l10n.calendarDeleteEventTitle,
      content: l10n.calendarDeleteEventConfirm(_event.title),
      confirmText: l10n.calendarDeleteEventAction,
      variant: SharedDialogVariant.danger,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    final error = await controller.deleteEvent(_event);
    if (!mounted) return;
    setState(() => _deleting = false);
    if (error != null) {
      SnackbarUtils.showError(msg: l10n.calendarDeleteEventFailed);
      return;
    }
    SnackbarUtils.showSuccess(msg: l10n.calendarDeleteEventSuccess);
    // 分栏布局下详情显示在次级面板里，Navigator.pop 关不掉，统一走 closeCurrent。
    FuiNavigation.closeCurrent(context, force: true);
  }

  Future<void> _openExternal(BuildContext context, String url) async {
    final l10n = AppLocalizations.of(context)!;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      SnackbarUtils.showMessage(msg: l10n.calendarOpenLinkFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final event = _event;
    final category = _category;
    final accent = CalendarColors.resolve(
      context,
      eventColor: event.color,
      categoryColor: category?.color ?? '',
    );
    final title = event.title.trim().isEmpty
        ? l10n.calendarUntitledEvent
        : event.title.trim();
    final showRsvp = event.rsvpEnabled || (category?.rsvpEnabled ?? false);
    final canEdit = event.canEdit && _controller != null;
    final hasExport = event.googleUrl.trim().isNotEmpty ||
        event.icalUrl.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        children: [
          Padding(
            padding: ForumLayout.pageHeadPadding,
            child: ForumPageHead(
              title: l10n.calendarEventDetailTitle,
              subtitle: category?.name.trim().isNotEmpty == true
                  ? category!.name.trim()
                  : null,
              actions: [
                if (canEdit) ...[
                  FUIIconButton(
                    icon: ForumIcons.edit,
                    tooltip: l10n.calendarEditEvent,
                    onPressed: _edit,
                  ),
                  FUIIconButton(
                    icon: ForumIcons.reject,
                    tooltip: l10n.calendarDeleteEventTitle,
                    variant: FUIIconButtonVariant.danger,
                    loading: _deleting,
                    onPressed: _deleting ? null : _delete,
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                ForumLayout.edge,
                FUITokens.gap4,
                ForumLayout.edge,
                FUITokens.gap24,
              ),
              children: [
                if (event.coverUrl.trim().isNotEmpty) ...[
                  _CoverImage(url: event.coverUrl.trim(), accent: accent),
                  const SizedBox(height: FUITokens.gap12),
                ],
                _HeaderCard(
                  title: title,
                  accent: accent,
                  categoryName: category?.name.trim() ?? '',
                  start: event.localStart,
                  end: event.end.toLocal(),
                  recurring: event.isRecurring,
                ),
                if (showRsvp) ...[
                  const SizedBox(height: FUITokens.gap12),
                  _RsvpCard(
                    event: event,
                    accent: accent,
                    busy: _rsvpBusy,
                    pending: _pendingRsvp,
                    onGoing: () => _rsvp(CalendarRsvpStatus.going),
                    onInterested: () => _rsvp(CalendarRsvpStatus.interested),
                  ),
                ],
                const SizedBox(height: FUITokens.gap12),
                _InfoCard(
                  children: [
                    _InfoRow(
                      icon: FluentIcons.clock_24_regular,
                      label: l10n.calendarEventTimeLabel,
                      value: _formatTimeRange(l10n, locale),
                      accent: accent,
                    ),
                    if (event.location.trim().isNotEmpty)
                      _InfoRow(
                        icon: FUIIcons.location,
                        label: l10n.calendarEventLocationLabel,
                        value: event.location.trim(),
                        accent: accent,
                      ),
                    if (category != null)
                      _InfoRow(
                        icon: ForumIcons.tags,
                        label: l10n.calendarEventCategoryLabel,
                        value: category.name.trim(),
                        accent: accent,
                        dotColor: accent,
                      ),
                    if (event.authorLabel.isNotEmpty)
                      _InfoRow(
                        icon: FUIIcons.person,
                        label: l10n.calendarEventOrganizerLabel,
                        value: event.authorLabel,
                        accent: accent,
                        leading: ForumUserAvatar(
                          name: event.authorLabel,
                          avatarUrl: event.avatarUrl,
                          size: 22,
                        ),
                      ),
                    if (event.goingCount > 0)
                      _InfoRow(
                        icon: FluentIcons.people_24_regular,
                        label: l10n.calendarEventAttendeesLabel,
                        value: l10n.calendarEventAttendeesCount(
                          event.goingCount,
                        ),
                        accent: accent,
                      ),
                    if (event.interestedCount > 0)
                      _InfoRow(
                        icon: FluentIcons.star_24_regular,
                        label: l10n.calendarEventInterestedLabel,
                        value: l10n.calendarEventInterestedCount(
                          event.interestedCount,
                        ),
                        accent: accent,
                      ),
                    if (event.isRecurring && event.rrule.trim().isNotEmpty)
                      _InfoRow(
                        icon: FluentIcons.arrow_repeat_all_24_regular,
                        label: l10n.calendarEventRepeatLabel,
                        value: describeRrule(l10n, event.rrule),
                        accent: accent,
                      ),
                  ],
                ),
                if (event.description.trim().isNotEmpty) ...[
                  const SizedBox(height: FUITokens.gap12),
                  _SectionCard(
                    title: l10n.calendarEventDescriptionLabel,
                    icon: ForumIcons.document,
                    child: ContentView(content: event.description.trim()),
                  ),
                ],
                if (event.discussionId != null ||
                    event.url.trim().isNotEmpty ||
                    hasExport) ...[
                  const SizedBox(height: FUITokens.gap16),
                  _ActionButtons(
                    discussionId: event.discussionId,
                    url: event.url.trim(),
                    googleUrl: event.googleUrl.trim(),
                    icalUrl: event.icalUrl.trim(),
                    onOpenExternal: (url) => _openExternal(context, url),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 事件时间的完整文案（含全天 / 跨天提示）。
  String _formatTimeRange(AppLocalizations l10n, String locale) {
    final s = _event.localStart;
    final e = _event.end.toLocal();
    final dateFmt = DateFormat.yMMMEd(locale);
    final timeFmt = DateFormat.jm(locale);

    if (_event.allDay) {
      // 全天事件的 end 通常是「次日 00:00」，显示时减一天。
      final displayEnd = e.subtract(const Duration(days: 1));
      final sameDay =
          s.year == displayEnd.year &&
          s.month == displayEnd.month &&
          s.day == displayEnd.day;
      final range = sameDay || displayEnd.isBefore(s)
          ? dateFmt.format(s)
          : '${dateFmt.format(s)} – ${dateFmt.format(displayEnd)}';
      return '$range · ${l10n.calendarEventAllDay}';
    }

    final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
    if (sameDay) {
      return '${dateFmt.format(s)} · ${timeFmt.format(s)} – ${timeFmt.format(e)}';
    }
    return '${dateFmt.format(s)} ${timeFmt.format(s)} – '
        '${dateFmt.format(e)} ${timeFmt.format(e)}';
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 封面图
// ═══════════════════════════════════════════════════════════════════════════

class _CoverImage extends StatelessWidget {
  const _CoverImage({required this.url, required this.accent});

  final String url;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(FUITokens.radiusLg),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(
          color: accent.withValues(alpha: 0.10),
          child: CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            errorWidget: () => Icon(
              FUIIcons.calendar,
              size: 40,
              color: colors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 头部：标题 + 状态标签
// ═══════════════════════════════════════════════════════════════════════════

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.title,
    required this.accent,
    required this.categoryName,
    required this.start,
    required this.end,
    this.recurring = false,
  });

  final String title;
  final Color accent;
  final String categoryName;
  final DateTime start;
  final DateTime end;

  /// 循环事件时显示「重复」标签。
  final bool recurring;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(FUITokens.gap14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: FUITokens.gap10),
                    Wrap(
                      spacing: FUITokens.gap6,
                      runSpacing: FUITokens.gap6,
                      children: [
                        if (categoryName.isNotEmpty)
                          _AccentTag(label: categoryName, color: accent),
                        if (recurring)
                          FUITag(
                            label: l10n.calendarEventRecurring,
                            icon: FluentIcons.arrow_repeat_all_24_regular,
                            variant: FUITagVariant.primary,
                          ),
                        _StatusTag(start: start, end: end),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// RSVP：参加 / 感兴趣 + 参与人头像
// ═══════════════════════════════════════════════════════════════════════════

class _RsvpCard extends StatelessWidget {
  const _RsvpCard({
    required this.event,
    required this.accent,
    required this.busy,
    required this.pending,
    required this.onGoing,
    required this.onInterested,
  });

  final CalendarEvent event;
  final Color accent;
  final bool busy;
  final CalendarRsvpStatus? pending;
  final VoidCallback onGoing;
  final VoidCallback onInterested;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final goingLabel = event.goingLabelOrNull ?? l10n.calendarRsvpGoing;
    final interestedLabel =
        event.interestedLabelOrNull ?? l10n.calendarRsvpInterested;
    final mine = event.myRsvp;
    final shown = <CalendarAttendee>[
      ...event.attendees.going,
      ...event.attendees.interested,
    ];

    return Container(
      padding: const EdgeInsets.all(FUITokens.gap14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _RsvpButton(
                  label: goingLabel,
                  count: event.goingCount,
                  icon: ForumIcons.checkmark,
                  selected: mine == CalendarRsvpStatus.going,
                  loading: busy && pending == CalendarRsvpStatus.going,
                  accent: accent,
                  onPressed: busy ? null : onGoing,
                ),
              ),
              const SizedBox(width: FUITokens.gap8),
              Expanded(
                child: _RsvpButton(
                  label: interestedLabel,
                  count: event.interestedCount,
                  icon: FluentIcons.star_24_regular,
                  selected: mine == CalendarRsvpStatus.interested,
                  loading: busy && pending == CalendarRsvpStatus.interested,
                  accent: accent,
                  onPressed: busy ? null : onInterested,
                ),
              ),
            ],
          ),
          if (shown.isNotEmpty) ...[
            const SizedBox(height: FUITokens.gap12),
            _AttendeeStrip(attendees: shown, accent: accent),
          ],
          if (mine != null) ...[
            const SizedBox(height: FUITokens.gap8),
            Text(
              l10n.calendarRsvpTapAgainToCancel,
              style: TextStyle(
                color: colors.textTertiary,
                fontSize: 11,
                height: 1.3,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 单个 RSVP 按钮：选中态用分类色填充，未选中为描边。
class _RsvpButton extends StatelessWidget {
  const _RsvpButton({
    required this.label,
    required this.count,
    required this.icon,
    required this.selected,
    required this.loading,
    required this.accent,
    required this.onPressed,
  });

  final String label;
  final int count;
  final IconData icon;
  final bool selected;
  final bool loading;
  final Color accent;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = selected ? colors.textInverse : accent;
    final bg = selected ? accent : accent.withValues(alpha: 0.10);
    final border = selected ? accent : accent.withValues(alpha: 0.35);
    final text = count > 0 ? '$label · $count' : label;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        child: Container(
          height: FUITokens.buttonHeight,
          padding: const EdgeInsets.symmetric(horizontal: FUITokens.gap10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusMd),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              else
                Icon(icon, size: FUITokens.iconSm, color: fg),
              const SizedBox(width: FUITokens.gap6),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 参与人头像条：最多显示 8 个头像，超出显示「+N」。
class _AttendeeStrip extends StatelessWidget {
  const _AttendeeStrip({required this.attendees, required this.accent});

  static const int _maxShown = 8;

  final List<CalendarAttendee> attendees;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final shown = attendees.take(_maxShown).toList();
    final overflow = attendees.length - shown.length;
    return Row(
      children: [
        SizedBox(
          height: 28,
          // 头像相互叠放，宽度 = 28 + (n-1)*20。
          width: 28 + (shown.length - 1) * 20.0 + (overflow > 0 ? 36 : 0),
          child: Stack(
            children: [
              for (var i = 0; i < shown.length; i++)
                Positioned(
                  left: i * 20.0,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 2),
                    ),
                    child: ForumUserAvatar(
                      name: shown[i].label,
                      avatarUrl: shown[i].avatarUrl,
                      size: 24,
                    ),
                  ),
                ),
              if (overflow > 0)
                Positioned(
                  left: shown.length * 20.0,
                  child: Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 2),
                    ),
                    child: Text(
                      '+$overflow',
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: FUITokens.gap8),
        Expanded(
          child: Text(
            l10n.calendarEventAttendeesCount(attendees.length),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// 事件状态标签：进行中 / 即将开始 / 已结束。
class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final (label, variant) = switch (now) {
      final n when n.isBefore(start) => (
        l10n.calendarEventStatusUpcoming,
        FUITagVariant.primary,
      ),
      final n when n.isAfter(end) => (
        l10n.calendarEventStatusEnded,
        FUITagVariant.neutral,
      ),
      _ => (l10n.calendarEventStatusOngoing, FUITagVariant.success),
    };
    return FUITag(label: label, variant: variant);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 信息卡
// ═══════════════════════════════════════════════════════════════════════════

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (children.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 52),
                child: Divider(height: 1, color: colors.border),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    this.leading,
    this.dotColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  /// 自定义左侧头像（组织者行）。
  final Widget? leading;

  /// 分类行的彩色圆点。
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FUITokens.gap12,
        vertical: FUITokens.gap10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(FUITokens.radiusSm),
            ),
            child: Icon(icon, size: FUITokens.iconSm, color: accent),
          ),
          const SizedBox(width: FUITokens.gap12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: FUITokens.gap6),
                    ] else if (dotColor != null) ...[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: FUITokens.gap6),
                    ],
                    Expanded(
                      child: Text(
                        value,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 描述卡
// ═══════════════════════════════════════════════════════════════════════════

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(FUITokens.gap14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: FUITokens.iconSm, color: colors.textTertiary),
              const SizedBox(width: FUITokens.gap6),
              Text(
                title,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap10),
          child,
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 底部操作：关联讨论 / 外链 / 导出到日历
// ═══════════════════════════════════════════════════════════════════════════

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.discussionId,
    required this.url,
    required this.googleUrl,
    required this.icalUrl,
    required this.onOpenExternal,
  });

  final int? discussionId;
  final String url;

  /// 服务端生成的「添加到 Google 日历」链接（完整 URL）。
  final String googleUrl;

  /// 服务端返回的 iCal 下载地址，可能是相对路径（如 `/api/calendar/feed.ics`），
  /// 需要拼上论坛根地址。
  final String icalUrl;

  final ValueChanged<String> onOpenExternal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hasDiscussion = discussionId != null;
    final hasUrl = url.isNotEmpty;
    final hasGoogle = googleUrl.isNotEmpty;
    final ical = _resolveIcalUrl();
    final hasIcal = ical != null;
    final hasExport = hasGoogle || hasIcal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasDiscussion)
          FUIButton(
            label: l10n.calendarEventOpenDiscussion,
            icon: ForumIcons.comments,
            fullWidth: true,
            onPressed: () => _openDiscussion(context, discussionId!),
          ),
        if (hasDiscussion && hasUrl) const SizedBox(height: FUITokens.gap8),
        if (hasUrl)
          FUIButton(
            label: l10n.calendarOpenLink,
            icon: FUIIcons.open,
            fullWidth: true,
            variant: hasDiscussion
                ? FUIButtonVariant.secondary
                : FUIButtonVariant.primary,
            onPressed: () => onOpenExternal(url),
          ),
        if (hasExport && (hasDiscussion || hasUrl))
          const SizedBox(height: FUITokens.gap8),
        if (hasExport)
          Row(
            children: [
              if (hasGoogle)
                Expanded(
                  child: FUIButton(
                    label: l10n.calendarExportGoogle,
                    icon: FluentIcons.calendar_add_24_regular,
                    small: true,
                    fullWidth: true,
                    variant: FUIButtonVariant.ghost,
                    onPressed: () => onOpenExternal(googleUrl),
                  ),
                ),
              if (hasGoogle && hasIcal) const SizedBox(width: FUITokens.gap8),
              if (hasIcal)
                Expanded(
                  child: FUIButton(
                    label: l10n.calendarExportIcs,
                    icon: FluentIcons.arrow_download_24_regular,
                    small: true,
                    fullWidth: true,
                    variant: FUIButtonVariant.ghost,
                    onPressed: () => onOpenExternal(ical),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  /// 把服务端返回的 iCal 地址解析为绝对 URL；无法解析时返回 null。
  String? _resolveIcalUrl() {
    if (icalUrl.isEmpty) return null;
    final parsed = Uri.tryParse(icalUrl);
    if (parsed == null) return null;
    if (parsed.hasScheme) return parsed.toString();
    final base = Uri.tryParse(getIt<ForumRepository>().baseUrl);
    if (base == null || !base.hasScheme) return null;
    final resolved = base.resolveUri(parsed);
    return resolved.toString();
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
}

// ═══════════════════════════════════════════════════════════════════════════
// 小组件
// ═══════════════════════════════════════════════════════════════════════════

class _AccentTag extends StatelessWidget {
  const _AccentTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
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
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
