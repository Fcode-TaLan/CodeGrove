/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:get/get.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/discussion_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/calendar/controller.dart';
import 'package:codegrove/pages/calendar/event_create_page.dart';
import 'package:codegrove/pages/calendar/event_detail_page.dart';
import 'package:codegrove/pages/calendar/widgets/calendar_colors.dart';
import 'package:codegrove/pages/calendar/widgets/event_card.dart';
import 'package:codegrove/pages/calendar/widgets/month_grid.dart';
import 'package:codegrove/pages/calendar/widgets/time_grid_view.dart';
import 'package:codegrove/pages/post_detail/view.dart';
import 'package:codegrove/pages/user/view.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/setting_util.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/widgets/forum/forum_user_avatar.dart';
import 'package:codegrove/widgets/shared_notice.dart';
import 'package:codegrove/widgets/two_column_loading_skeleton.dart';
import 'package:intl/intl.dart';

/// 日历活动页（ernestdefoe-calendar）。
///
/// 月视图为默认视图（服务端 `defaultView` 可改为列表），周起始日由
/// 服务端 `weekStartsOn` 决定。事件、分类、活跃度、纪念日四个数据源
/// 由 [CalendarController] 统一加载。
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage>
    with AutomaticKeepAliveClientMixin {
  late final CalendarController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<CalendarController>(
      tag: CalendarController.tag,
    )
        ? Get.find<CalendarController>(tag: CalendarController.tag)
        : Get.put(CalendarController(), tag: CalendarController.tag);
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
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Column(
        children: [
          Padding(
            padding: ForumLayout.pageHeadPadding,
            child: ForumPageHead(
              title: l10n.moreCalendarTitle,
              subtitle: l10n.moreCalendarSubtitle,
              showNavigation: true,
              actions: [
                // canCreateEvent 是普通 getter（会话 + 服务端标志），不是
                // 响应式变量；用 Obx 包裹会触发 GetX「improper use」错误。
                if (controller.canCreateEvent)
                  FUIIconButton(
                    icon: FUIIcons.calendarAdd,
                    variant: FUIIconButtonVariant.ghost,
                    tooltip: l10n.calendarNewEvent,
                    onPressed: () => _openCreateEvent(context),
                  ),
              ],
            ),
          ),
          _CalendarToolbar(controller: controller, l10n: l10n),
          Expanded(
            child: Obx(() {
              final loading = controller.isLoading.value;
              final loaded = controller.hasLoaded.value;
              final err = controller.error.value;
              final hasData = controller.snapshot.value.eventsLoaded;

              if (!loaded || (loading && !hasData)) {
                return const _CalendarLoadingSkeleton();
              }
              if (err != null && !hasData) {
                return NoticeWidget(
                  emoji: '⚠️',
                  title: l10n.calendarLoadFailedTitle,
                  tips: _errorTips(l10n, err),
                );
              }
              return FUIRefresh(
                onRefresh: controller.refresh,
                refreshOnStart: false,
                loadEnabled: false,
                childBuilder: (context, physics) => Obx(() {
                  final mode = controller.viewMode.value;
                  return CustomScrollView(
                    physics: physics,
                    slivers: [
                      if (mode == CalendarViewMode.month) ...[
                        SliverToBoxAdapter(
                          child: _MonthSection(
                            controller: controller,
                            l10n: l10n,
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: SizedBox(height: ForumLayout.sectionGap),
                        ),
                        ..._dayEventsSlivers(context, l10n),
                      ] else if (mode.isTimeGrid) ...[
                        SliverToBoxAdapter(
                          child: _TimeGridSection(
                            controller: controller,
                            l10n: l10n,
                          ),
                        ),
                      ] else ...[
                        ..._upcomingSlivers(context, l10n),
                      ],
                      if (controller.showCelebrations &&
                          controller.celebrations.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _CelebrationsSection(
                            celebrations: controller.celebrations,
                            l10n: l10n,
                          ),
                        ),
                      if (controller.showMemories &&
                          controller.memories.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _MemoriesSection(
                            memories: controller.memories,
                            l10n: l10n,
                          ),
                        ),
                      if (controller.showPulse &&
                          controller.leaders.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _LeadersSection(
                            leaders: controller.leaders,
                            l10n: l10n,
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: _SubscribeCard(
                          url: controller.subscriptionUrl,
                          l10n: l10n,
                        ),
                      ),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: FUITokens.gap24),
                      ),
                    ],
                  );
                }),
              );
            }),
          ),
        ],
      ),
    );
  }

  /// 选中日期的事件列表（月视图下方）。
  List<Widget> _dayEventsSlivers(BuildContext context, AppLocalizations l10n) {
    final events = controller.eventsOnSelectedDay;
    final day = controller.selectedDay.value;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            ForumLayout.edge,
            FUITokens.gap8,
            ForumLayout.edge,
            FUITokens.gap4,
          ),
          child: Text(
            l10n.calendarEventsOn(DateFormat.MMMEd(_locale(context)).format(day)),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: context.colors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      if (events.isEmpty)
        SliverToBoxAdapter(
          child: _InlineEmpty(
            icon: FUIIcons.calendar,
            text: l10n.calendarNoEventsOnDay,
          ),
        )
      else
        SliverList.builder(
          itemCount: events.length,
          itemBuilder: (context, index) => Padding(
            padding: ForumLayout.listItemPadding,
            child: CalendarEventCard(
              event: events[index],
              category: controller.snapshot.value.categoryOf(
                events[index].categoryId,
              ),
            ),
          ),
        ),
    ];
  }

  /// 列表模式：从今天开始的即将到来的事件。
  List<Widget> _upcomingSlivers(BuildContext context, AppLocalizations l10n) {
    final events = controller.upcomingEvents;
    if (events.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoticeWidget(
            emoji: '📅',
            title: l10n.calendarEmptyTitle,
            tips: l10n.calendarEmptyTips,
          ),
        ),
      ];
    }
    final grouped = <DateTime, List<CalendarEvent>>{};
    for (final e in events) {
      final s = e.localStart;
      grouped
          .putIfAbsent(DateTime(s.year, s.month, s.day), () => [])
          .add(e);
    }
    final days = grouped.keys.toList()..sort();
    final locale = _locale(context);
    return [
      for (final day in days) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              ForumLayout.edge,
              FUITokens.gap12,
              ForumLayout.edge,
              FUITokens.gap4,
            ),
            child: Text(
              _dayHeader(context, day, locale),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: context.colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        SliverList.builder(
          itemCount: grouped[day]!.length,
          itemBuilder: (context, index) => Padding(
            padding: ForumLayout.listItemPadding,
            child: CalendarEventCard(
              event: grouped[day]![index],
              category: controller.snapshot.value.categoryOf(
                grouped[day]![index].categoryId,
              ),
            ),
          ),
        ),
      ],
    ];
  }

  String _dayHeader(BuildContext context, DateTime day, String locale) {
    final today = DateTime.now();
    final isToday =
        day.year == today.year && day.month == today.month && day.day == today.day;
    final text = DateFormat.MMMEd(locale).format(day);
    return isToday ? '$text · ${AppLocalizations.of(context)!.calendarToday}' : text;
  }

  /// 打开新建事件页。
  ///
  /// 入口按钮仅在服务端 `canCreateEvent` 为 true 时显示；
  /// 新建成功后由 [CalendarController.createEvent] 刷新列表。
  void _openCreateEvent(BuildContext context) {
    FuiNavigation.openDetail(
      context,
      title: AppLocalizations.of(context)!.calendarNewEvent,
      builder: (_) => CalendarEventCreatePage(
        controller: controller,
        initialDay: controller.selectedDay.value,
      ),
    );
  }

  static String _locale(BuildContext context) =>
      Localizations.localeOf(context).toLanguageTag();

  static String _errorTips(AppLocalizations l10n, RepoError err) {
    return switch (err.type) {
      RepoErrorType.extensionUnavailable => l10n.calendarExtensionMissingTips,
      RepoErrorType.network || RepoErrorType.timeout => l10n.pointsNetworkErrorTips,
      _ => l10n.calendarLoadFailedTips,
    };
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 工具栏：视图切换 + 月份导航 + 今天
// ═══════════════════════════════════════════════════════════════════════════

class _CalendarToolbar extends StatelessWidget {
  const _CalendarToolbar({required this.controller, required this.l10n});

  final CalendarController controller;
  final AppLocalizations l10n;

  static const List<CalendarViewMode> _modes = [
    CalendarViewMode.month,
    CalendarViewMode.week,
    CalendarViewMode.day,
    CalendarViewMode.list,
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ForumLayout.edge,
        0,
        ForumLayout.edge,
        ForumLayout.cardGap,
      ),
      child: Row(
        children: [
          Expanded(
            child: Obx(() {
              final mode = controller.viewMode.value;
              return FUIButtonGroupTabBar(
                items: [
                  FUIButtonGroupTabItem(
                    icon: FUIIcons.calendar,
                    label: l10n.calendarViewMonth,
                  ),
                  FUIButtonGroupTabItem(
                    icon: FluentIcons.calendar_work_week_24_regular,
                    label: l10n.calendarViewWeek,
                  ),
                  FUIButtonGroupTabItem(
                    icon: FluentIcons.calendar_day_24_regular,
                    label: l10n.calendarViewDay,
                  ),
                  FUIButtonGroupTabItem(
                    icon: FUIIcons.list,
                    label: l10n.calendarViewList,
                  ),
                ],
                selectedIndex: _modes.indexOf(mode),
                onSelected: (i) => controller.selectViewMode(_modes[i]),
                showLabels: !SettingsUtil.buttonGroupIconOnly,
                alignment: SettingsUtil.buttonGroupAlignment.alignment,
              );
            }),
          ),
          const SizedBox(width: FUITokens.gap8),
          Obx(() {
            final mode = controller.viewMode.value;
            if (mode == CalendarViewMode.list) return const SizedBox.shrink();
            final isMonth = mode == CalendarViewMode.month;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FUIIconButton(
                  icon: FUIIcons.chevronLeft,
                  variant: FUIIconButtonVariant.ghost,
                  tooltip: isMonth
                      ? l10n.calendarPreviousMonth
                      : l10n.calendarPreviousPeriod,
                  onPressed: isMonth
                      ? controller.goToPreviousMonth
                      : controller.goToPreviousPeriod,
                ),
                FUIIconButton(
                  icon: FUIIcons.today,
                  variant: FUIIconButtonVariant.ghost,
                  tooltip: l10n.calendarToday,
                  onPressed: controller.goToToday,
                ),
                FUIIconButton(
                  icon: FUIIcons.chevronRight,
                  variant: FUIIconButtonVariant.ghost,
                  tooltip: isMonth
                      ? l10n.calendarNextMonth
                      : l10n.calendarNextPeriod,
                  onPressed: isMonth
                      ? controller.goToNextMonth
                      : controller.goToNextPeriod,
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 周 / 日视图：区间标题 + 分类筛选 + 时间网格
// ═══════════════════════════════════════════════════════════════════════════

class _TimeGridSection extends StatelessWidget {
  const _TimeGridSection({required this.controller, required this.l10n});

  final CalendarController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final locale = _CalendarPageState._locale(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ForumLayout.edge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Obx(() {
            final mode = controller.viewMode.value;
            final text = mode == CalendarViewMode.day
                ? DateFormat.yMMMEd(locale).format(controller.selectedDay.value)
                : controller.weekRangeLabel(locale);
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                FUITokens.gap4,
                FUITokens.gap4,
                FUITokens.gap4,
                FUITokens.gap8,
              ),
              child: Text(
                text,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: context.colors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            );
          }),
          _CategoryFilterRow(controller: controller, l10n: l10n),
          const SizedBox(height: FUITokens.gap8),
          Obx(() {
            // 固定高度：24 小时 × 56，网格内部自行滚动。
            return SizedBox(
              height: 640,
              child: CalendarTimeGridView(
                days: controller.timeGridDays,
                eventsOn: controller.eventsOn,
                weekStartsOn: controller.weekStartsOn,
                locale: locale,
                allDayLabel: l10n.calendarAllDay,
                categoryOf: controller.snapshot.value.categoryOf,
                onDaySelected: controller.selectDay,
                onEventTap: (event) => _openEventDetail(context, event),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _openEventDetail(BuildContext context, CalendarEvent event) {
    FuiNavigation.openDetail(
      context,
      builder: (_) => CalendarEventDetailPage(
        event: event,
        category: controller.snapshot.value.categoryOf(event.categoryId),
      ),
    );
  }
}

/// 分类筛选 chip 行（月视图与周 / 日视图共用）。
class _CategoryFilterRow extends StatelessWidget {
  const _CategoryFilterRow({required this.controller, required this.l10n});

  final CalendarController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final categories = controller.categories;
      if (categories.isEmpty) return const SizedBox.shrink();
      final selected = controller.categoryFilter.value;
      return SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: categories.length + 1,
          separatorBuilder: (_, _) => const SizedBox(width: FUITokens.gap8),
          itemBuilder: (context, index) {
            if (index == 0) {
              return _FilterChip(
                label: l10n.calendarCategoryAll,
                selected: selected == null,
                onTap: () => controller.setCategoryFilter(null),
              );
            }
            final c = categories[index - 1];
            return _FilterChip(
              label: c.name,
              selected: selected == c.id,
              color: CalendarColors.parseHex(c.color),
              onTap: () => controller.setCategoryFilter(c.id),
            );
          },
        ),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 月视图：月份标题 + 分类筛选 + 网格
// ═══════════════════════════════════════════════════════════════════════════

class _MonthSection extends StatelessWidget {
  const _MonthSection({required this.controller, required this.l10n});

  final CalendarController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final locale = _CalendarPageState._locale(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ForumLayout.edge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Obx(() {
            final month = controller.focusedMonth.value;
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                FUITokens.gap4,
                FUITokens.gap4,
                FUITokens.gap4,
                FUITokens.gap8,
              ),
              child: Text(
                DateFormat.yMMMM(locale).format(month),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: context.colors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            );
          }),
          _CategoryFilterRow(controller: controller, l10n: l10n),
          const SizedBox(height: FUITokens.gap8),
          Obx(() {
            return CalendarMonthGrid(
              month: controller.focusedMonth.value,
              selectedDay: controller.selectedDay.value,
              weekStartsOn: controller.weekStartsOn,
              eventCountOn: controller.snapshot.value.eventCountOn,
              pulseCountOn: controller.showPulse
                  ? controller.pulse.countOn
                  : null,
              onDaySelected: controller.selectDay,
              locale: locale,
            );
          }),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 纪念日 / 生日
// ═══════════════════════════════════════════════════════════════════════════

class _CelebrationsSection extends StatelessWidget {
  const _CelebrationsSection({
    required this.celebrations,
    required this.l10n,
  });

  final List<CalendarCelebration> celebrations;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ForumLayout.edge,
        FUITokens.gap16,
        ForumLayout.edge,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: FUITokens.gap4),
            child: Text(
              l10n.calendarCelebrationsTitle,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: context.colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: FUITokens.gap8),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: celebrations.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: FUITokens.gap8),
              itemBuilder: (context, index) {
                final c = celebrations[index];
                return _CelebrationCard(celebration: c, l10n: l10n);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CelebrationCard extends StatelessWidget {
  const _CelebrationCard({required this.celebration, required this.l10n});

  final CalendarCelebration celebration;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final emoji = celebration.isBirthday ? '🎂' : '🎉';
    final subtitle = celebration.isBirthday
        ? l10n.calendarBirthday
        : l10n.calendarAnniversaryYears(celebration.years);
    return Container(
      width: 160,
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: FUITokens.gap8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  celebration.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.textTertiary,
                  ),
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
// 那年今日：往年同一天发布的帖子
// ═══════════════════════════════════════════════════════════════════════════

class _MemoriesSection extends StatelessWidget {
  const _MemoriesSection({required this.memories, required this.l10n});

  final List<CalendarMemory> memories;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ForumLayout.edge,
        FUITokens.gap16,
        ForumLayout.edge,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: FluentIcons.history_24_regular,
            title: l10n.calendarMemoriesTitle,
          ),
          const SizedBox(height: FUITokens.gap8),
          for (final memory in memories)
            Padding(
              padding: const EdgeInsets.only(bottom: FUITokens.gap8),
              child: _MemoryCard(memory: memory, l10n: l10n),
            ),
        ],
      ),
    );
  }
}

class _MemoryCard extends StatefulWidget {
  const _MemoryCard({required this.memory, required this.l10n});

  final CalendarMemory memory;
  final AppLocalizations l10n;

  @override
  State<_MemoryCard> createState() => _MemoryCardState();
}

class _MemoryCardState extends State<_MemoryCard> {
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    final l10n = widget.l10n;
    setState(() => _opening = true);
    try {
      final result = await getIt<DiscussionRepository>().getDiscussionById(
        widget.memory.id.toString(),
      );
      final detail = result.data;
      if (detail == null) {
        SnackbarUtils.showMessage(msg: l10n.calendarOpenDiscussionFailed);
        return;
      }
      if (!mounted) return;
      await FuiNavigation.openDetail(
        context,
        builder: (_) => PostPage(item: detail.toSummary(), embedded: true),
      );
    } catch (e, s) {
      LogUtil.errorE('[Calendar] open memory ${widget.memory.id} failed', e, s);
      if (!mounted) return;
      SnackbarUtils.showMessage(msg: l10n.calendarOpenDiscussionFailed);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = widget.l10n;
    final memory = widget.memory;
    final locale = _CalendarPageState._locale(context);
    final created = memory.createdAt;
    final meta = <String>[
      if (memory.yearsAgo > 0) l10n.calendarMemoryYearsAgo(memory.yearsAgo),
      if (created != null) DateFormat.yMMMd(locale).format(created),
      if (memory.commentCount > 0)
        l10n.calendarMemoryReplies(memory.commentCount),
    ];
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _open,
        child: Container(
          padding: const EdgeInsets.all(FUITokens.gap12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusMd),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(FUITokens.radiusSm),
                ),
                alignment: Alignment.center,
                child: _opening
                    ? SizedBox(
                        width: FUITokens.iconSm,
                        height: FUITokens.iconSm,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.primary,
                        ),
                      )
                    : Icon(
                        FluentIcons.sparkle_24_regular,
                        size: FUITokens.iconMd,
                        color: colors.primary,
                      ),
              ),
              const SizedBox(width: FUITokens.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      memory.title.isEmpty
                          ? l10n.calendarMemoryUntitled
                          : memory.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: FUITokens.gap4),
                      Text(
                        meta.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: FUITokens.gap8),
              Icon(
                FUIIcons.chevronRight,
                size: FUITokens.iconSm,
                color: colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 活跃排行：本周发帖 / 回复最多的成员
// ═══════════════════════════════════════════════════════════════════════════

class _LeadersSection extends StatelessWidget {
  const _LeadersSection({required this.leaders, required this.l10n});

  final List<CalendarPulseLeader> leaders;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ForumLayout.edge,
        FUITokens.gap16,
        ForumLayout.edge,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: FluentIcons.trophy_24_regular,
            title: l10n.calendarLeadersTitle,
          ),
          const SizedBox(height: FUITokens.gap8),
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(FUITokens.radiusMd),
              border: Border.all(color: colors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < leaders.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: FUITokens.gap12,
                      endIndent: FUITokens.gap12,
                      color: colors.border,
                    ),
                  _LeaderRow(
                    rank: i + 1,
                    leader: leaders[i],
                    l10n: l10n,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaderRow extends StatelessWidget {
  const _LeaderRow({
    required this.rank,
    required this.leader,
    required this.l10n,
  });

  final int rank;
  final CalendarPulseLeader leader;
  final AppLocalizations l10n;

  Color _rankColor(BuildContext context) {
    final colors = context.colors;
    return switch (rank) {
      1 => const Color(0xFFF5A623),
      2 => const Color(0xFF9AA3B2),
      3 => const Color(0xFFC9824A),
      _ => colors.textTertiary,
    };
  }

  void _openUser(BuildContext context) {
    if (leader.userId <= 0) return;
    FuiNavigation.openDetail(
      context,
      builder: (_) => UserPage(userId: leader.userId, embedded: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rankColor = _rankColor(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: leader.userId > 0 ? () => _openUser(context) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FUITokens.gap12,
            vertical: FUITokens.gap10,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '$rank',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: rankColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: FUITokens.gap8),
              ForumUserAvatar(
                name: leader.label,
                avatarUrl: leader.avatarUrl,
                size: 32,
              ),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: Text(
                  leader.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: FUITokens.gap8),
              FUITag(
                label: l10n.calendarLeaderActivity(leader.count),
                icon: rank <= 3 ? FluentIcons.fire_24_regular : null,
                variant: rank == 1
                    ? FUITagVariant.warning
                    : FUITagVariant.neutral,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 订阅日历：复制 feed.ics 地址到剪贴板
// ═══════════════════════════════════════════════════════════════════════════

class _SubscribeCard extends StatelessWidget {
  const _SubscribeCard({required this.url, required this.l10n});

  final String url;
  final AppLocalizations l10n;

  Future<void> _copy(BuildContext context) async {
    if (url.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    SnackbarUtils.showSuccess(msg: l10n.calendarSubscribeCopied);
  }

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ForumLayout.edge,
        FUITokens.gap16,
        ForumLayout.edge,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(FUITokens.gap12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(FUITokens.radiusMd),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: BorderRadius.circular(FUITokens.radiusSm),
              ),
              alignment: Alignment.center,
              child: Icon(
                FluentIcons.calendar_sync_24_regular,
                size: FUITokens.iconMd,
                color: colors.primary,
              ),
            ),
            const SizedBox(width: FUITokens.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.calendarSubscribeTitle,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.calendarSubscribeTips,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.textTertiary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: FUITokens.gap8),
            FUIButton(
              label: l10n.calendarSubscribeCopy,
              icon: FluentIcons.copy_24_regular,
              variant: FUIButtonVariant.secondary,
              small: true,
              onPressed: () => _copy(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// 带图标的区块小标题（「那年今日」「活跃排行」共用）。
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(left: FUITokens.gap4),
      child: Row(
        children: [
          Icon(icon, size: FUITokens.iconSm, color: colors.textSecondary),
          const SizedBox(width: FUITokens.gap6),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 分类筛选 chip
// ═══════════════════════════════════════════════════════════════════════════

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 分类颜色；为 null 时使用主题色。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = color ?? colors.primary;
    return Material(
      color: selected ? accent.withValues(alpha: 0.14) : colors.surfaceAlt,
      borderRadius: BorderRadius.circular(FUITokens.radiusFull),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: FUITokens.gap12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusFull),
            border: Border.all(
              color: selected ? accent : colors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (color != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: FUITokens.gap4),
              ],
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected ? accent : colors.textSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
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
// 内联空态
// ═══════════════════════════════════════════════════════════════════════════

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ForumLayout.edge,
        vertical: FUITokens.gap16,
      ),
      child: Row(
        children: [
          Icon(icon, size: FUITokens.iconMd, color: context.colors.textTertiary),
          const SizedBox(width: FUITokens.gap8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: context.colors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 日历加载态：双列骨架，每格模拟「月网格 + 事件条」的真实布局。
class _CalendarLoadingSkeleton extends StatelessWidget {
  const _CalendarLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TwoColumnLoadingSkeleton(
      cardHeight: 220,
      reservedHeight: 220,
      maxRows: 2,
      itemBuilder: (context, palette) => DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(FUITokens.radiusLg),
          border: Border.all(color: colors.border),
        ),
        child: SizedBox(
          height: 220,
          child: Padding(
            padding: const EdgeInsets.all(FUITokens.gap12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 月份标题
                Container(width: 120, height: 18, decoration: palette.line()),
                const SizedBox(height: FUITokens.gap12),
                // 月网格：7 列 × 4 行的占位圆点
                for (var row = 0; row < 4; row++) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(
                      7,
                      (_) => Container(
                        width: 22,
                        height: 22,
                        decoration: palette.block(
                          radius: FUITokens.radiusFull,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: FUITokens.gap8),
                ],
                const Spacer(),
                // 事件条
                Container(
                  width: double.infinity,
                  height: 14,
                  decoration: palette.block(radius: FUITokens.radiusSm),
                ),
                const SizedBox(height: FUITokens.gap8),
                FractionallySizedBox(
                  widthFactor: 0.6,
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 14,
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
