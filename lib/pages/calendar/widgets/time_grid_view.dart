/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'dart:async';

import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/pages/calendar/widgets/calendar_colors.dart';
import 'package:intl/intl.dart';

/// 周 / 日视图的时间网格。
///
/// - 纵向为 0–24 时的小时刻度，每小时固定高度 [hourHeight]。
/// - 事件按本地起止时间定位到对应列；重叠事件并排分列。
/// - 全天事件（含跨天事件）显示在顶部横条，不占用小时刻度。
/// - 今天在当前时刻显示一条红色时间线，并自动滚动到可见区域。
class CalendarTimeGridView extends StatefulWidget {
  const CalendarTimeGridView({
    super.key,
    required this.days,
    required this.eventsOn,
    required this.weekStartsOn,
    required this.locale,
    required this.allDayLabel,
    required this.onDaySelected,
    required this.onEventTap,
    this.categoryOf,
    this.hourHeight = 56,
    this.initialHour = 8,
  });

  /// 要显示的日期（周视图 7 天，日视图 1 天）。
  final List<DateTime> days;

  /// 返回某天的事件（已筛选、按开始时间排序）。
  final List<CalendarEvent> Function(DateTime day) eventsOn;

  /// 1 = 周一 … 7 = 周日。
  final int weekStartsOn;

  final String locale;

  /// 全天事件条的标题（如「全天」）。
  final String allDayLabel;

  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<CalendarEvent> onEventTap;

  /// 分类查询（用于事件颜色回退）。
  final CalendarCategory? Function(int? id)? categoryOf;

  /// 每小时的高度。
  final double hourHeight;

  /// 首次显示时滚动到的小时。
  final int initialHour;

  @override
  State<CalendarTimeGridView> createState() => _CalendarTimeGridViewState();
}

class _CalendarTimeGridViewState extends State<CalendarTimeGridView> {
  static const double _gutterWidth = 44;
  static const double _minColumnWidth = 64;

  late final ScrollController _scroll;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController(
      initialScrollOffset: widget.initialHour * widget.hourHeight,
    );
    // 每分钟刷新一次当前时间线。
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  bool get _isWeek => widget.days.length > 1;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final days = widget.days;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ForumLayout.edge),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(FUITokens.radiusMd),
          border: Border.all(color: colors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(FUITokens.radiusMd),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gridWidth = constraints.maxWidth - _gutterWidth;
              final columnWidth = _isWeek
                  ? (gridWidth / days.length).clamp(
                      _minColumnWidth,
                      double.infinity,
                    )
                  : gridWidth;
              final totalWidth = _gutterWidth + columnWidth * days.length;
              final needsHorizontalScroll = totalWidth > constraints.maxWidth;

              final body = SizedBox(
                width: totalWidth,
                child: Column(
                  children: [
                    _DayHeaderRow(
                      days: days,
                      gutterWidth: _gutterWidth,
                      columnWidth: columnWidth,
                      locale: widget.locale,
                      onDaySelected: widget.onDaySelected,
                    ),
                    _AllDayRow(
                      days: days,
                      eventsOn: widget.eventsOn,
                      gutterWidth: _gutterWidth,
                      columnWidth: columnWidth,
                      label: widget.allDayLabel,
                      categoryOf: widget.categoryOf,
                      onEventTap: widget.onEventTap,
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scroll,
                        child: SizedBox(
                          height: widget.hourHeight * 24,
                          child: Stack(
                            children: [
                              _HourLines(
                                hourHeight: widget.hourHeight,
                                gutterWidth: _gutterWidth,
                                columnWidth: columnWidth,
                                dayCount: days.length,
                              ),
                              for (var i = 0; i < days.length; i++)
                                _DayEventsLayer(
                                  day: days[i],
                                  events: _timedEvents(days[i]),
                                  left: _gutterWidth + i * columnWidth,
                                  width: columnWidth,
                                  hourHeight: widget.hourHeight,
                                  locale: widget.locale,
                                  categoryOf: widget.categoryOf,
                                  onEventTap: widget.onEventTap,
                                ),
                              _NowIndicator(
                                days: days,
                                gutterWidth: _gutterWidth,
                                columnWidth: columnWidth,
                                hourHeight: widget.hourHeight,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );

              if (!needsHorizontalScroll) return body;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: body,
              );
            },
          ),
        ),
      ),
    );
  }

  /// 非全天事件（按开始时间排序）。
  List<CalendarEvent> _timedEvents(DateTime day) {
    return [
      for (final e in widget.eventsOn(day))
        if (!e.allDay) e,
    ];
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 顶部：日期标题行
// ═══════════════════════════════════════════════════════════════════════════

class _DayHeaderRow extends StatelessWidget {
  const _DayHeaderRow({
    required this.days,
    required this.gutterWidth,
    required this.columnWidth,
    required this.locale,
    required this.onDaySelected,
  });

  final List<DateTime> days;
  final double gutterWidth;
  final double columnWidth;
  final String locale;
  final ValueChanged<DateTime> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final today = DateTime.now();
    return Container(
      height: 56,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          SizedBox(width: gutterWidth),
          for (final day in days)
            SizedBox(
              width: columnWidth,
              child: _DayHeaderCell(
                day: day,
                isToday: _sameDay(day, today),
                locale: locale,
                onTap: () => onDaySelected(day),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayHeaderCell extends StatelessWidget {
  const _DayHeaderCell({
    required this.day,
    required this.isToday,
    required this.locale,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final String locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: isToday,
      label: DateFormat.yMd(locale).format(day),
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              DateFormat.E(locale).format(day),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: isToday ? colors.primary : colors.textTertiary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isToday ? colors.primary : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${day.day}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isToday ? colors.textInverse : colors.textPrimary,
                  fontWeight: FontWeight.w800,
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
// 全天事件条
// ═══════════════════════════════════════════════════════════════════════════

class _AllDayRow extends StatelessWidget {
  const _AllDayRow({
    required this.days,
    required this.eventsOn,
    required this.gutterWidth,
    required this.columnWidth,
    required this.label,
    required this.onEventTap,
    this.categoryOf,
  });

  final List<DateTime> days;
  final List<CalendarEvent> Function(DateTime day) eventsOn;
  final double gutterWidth;
  final double columnWidth;
  final String label;
  final ValueChanged<CalendarEvent> onEventTap;
  final CalendarCategory? Function(int? id)? categoryOf;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final perDay = [
      for (final day in days)
        [
          for (final e in eventsOn(day))
            if (e.allDay) e,
        ],
    ];
    final hasAny = perDay.any((list) => list.isNotEmpty);

    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: gutterWidth,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          for (var i = 0; i < days.length; i++)
            SizedBox(
              width: columnWidth,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 3, 2, 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final event in perDay[i])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: _AllDayChip(
                          event: event,
                          color: CalendarColors.resolve(
                            context,
                            eventColor: event.color,
                            categoryColor: categoryOf?.call(event.categoryId)?.color ?? '',
                          ),
                          onTap: () => onEventTap(event),
                        ),
                      ),
                    // 无全天事件时撑起最小高度，保持各列对齐。
                    if (!hasAny) const SizedBox(height: 22),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AllDayChip extends StatelessWidget {
  const _AllDayChip({
    required this.event,
    required this.color,
    required this.onTap,
  });

  final CalendarEvent event;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(FUITokens.radiusXs),
      child: InkWell(
        borderRadius: BorderRadius.circular(FUITokens.radiusXs),
        onTap: onTap,
        child: Container(
          height: 20,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusXs),
            border: Border(left: BorderSide(color: color, width: 3)),
          ),
          child: Text(
            event.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 小时刻度线
// ═══════════════════════════════════════════════════════════════════════════

class _HourLines extends StatelessWidget {
  const _HourLines({
    required this.hourHeight,
    required this.gutterWidth,
    required this.columnWidth,
    required this.dayCount,
  });

  final double hourHeight;
  final double gutterWidth;
  final double columnWidth;
  final int dayCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: colors.textTertiary,
      fontSize: 10,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Stack(
      children: [
        // 列分隔线
        for (var i = 1; i < dayCount; i++)
          Positioned(
            left: gutterWidth + i * columnWidth,
            top: 0,
            bottom: 0,
            child: Container(width: 1, color: colors.border),
          ),
        // 小时线 + 标签
        for (var h = 0; h < 24; h++) ...[
          Positioned(
            left: 0,
            right: 0,
            top: h * hourHeight,
            child: Container(height: 1, color: colors.border),
          ),
          Positioned(
            left: 0,
            top: h * hourHeight - 6,
            width: gutterWidth,
            child: Text(
              '${h.toString().padLeft(2, '0')}:00',
              textAlign: TextAlign.center,
              style: labelStyle,
            ),
          ),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 单日事件层：定位 + 重叠分列
// ═══════════════════════════════════════════════════════════════════════════

class _DayEventsLayer extends StatelessWidget {
  const _DayEventsLayer({
    required this.day,
    required this.events,
    required this.left,
    required this.width,
    required this.hourHeight,
    required this.locale,
    required this.onEventTap,
    this.categoryOf,
  });

  final DateTime day;
  final List<CalendarEvent> events;
  final double left;
  final double width;
  final double hourHeight;
  final String locale;
  final ValueChanged<CalendarEvent> onEventTap;
  final CalendarCategory? Function(int? id)? categoryOf;

  @override
  Widget build(BuildContext context) {
    final placed = _layout(events, day, hourHeight);
    return Stack(
      children: [
        for (final p in placed)
          Positioned(
            left: left + 2 + p.column * (width - 4) / p.columnCount,
            top: p.top,
            width: (width - 4) / p.columnCount - 2,
            height: p.height,
            child: _TimedEventBlock(
              event: p.event,
              color: CalendarColors.resolve(
                context,
                eventColor: p.event.color,
                categoryColor:
                    categoryOf?.call(p.event.categoryId)?.color ?? '',
              ),
              compact: p.height < 40,
              locale: locale,
              onTap: () => onEventTap(p.event),
            ),
          ),
      ],
    );
  }

  /// 把事件按起止时间定位到小时刻度上，并为重叠事件分配列。
  ///
  /// 算法：按开始时间排序，依次放入第一个「上一事件已结束」的列；
  /// 同一重叠簇内的所有事件共享相同的列数，保证宽度一致。
  static List<_PlacedEvent> _layout(
    List<CalendarEvent> events,
    DateTime day,
    double hourHeight,
  ) {
    if (events.isEmpty) return const [];
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final sorted = [...events]
      ..sort((a, b) {
        final c = a.start.compareTo(b.start);
        return c != 0 ? c : b.end.compareTo(a.end);
      });

    final result = <_PlacedEvent>[];
    // 当前重叠簇：列索引 → 该列最后一个事件的结束时间。
    final columnEnds = <DateTime>[];
    var cluster = <_PlacedEvent>[];
    var clusterEnd = dayStart;

    void flushCluster() {
      if (cluster.isEmpty) return;
      final count = columnEnds.length;
      result.addAll([
        for (final p in cluster)
          _PlacedEvent(
            event: p.event,
            top: p.top,
            height: p.height,
            column: p.column,
            columnCount: count,
          ),
      ]);
      cluster = [];
      columnEnds.clear();
    }

    for (final event in sorted) {
      final s = event.start.toLocal();
      final e = event.end.toLocal();
      final effectiveEnd = e.isAfter(s) ? e : s.add(const Duration(minutes: 30));

      // 裁剪到当天范围内。
      final clipStart = s.isBefore(dayStart) ? dayStart : s;
      final clipEnd = effectiveEnd.isAfter(dayEnd) ? dayEnd : effectiveEnd;
      if (!clipEnd.isAfter(clipStart)) continue;

      // 与当前簇不再重叠 → 结算上一簇。
      if (cluster.isNotEmpty && !s.isBefore(clusterEnd)) {
        flushCluster();
      }

      // 找到第一个可用的列。
      var column = -1;
      for (var i = 0; i < columnEnds.length; i++) {
        if (!s.isBefore(columnEnds[i])) {
          column = i;
          break;
        }
      }
      if (column == -1) {
        column = columnEnds.length;
        columnEnds.add(clipEnd);
      } else {
        columnEnds[column] = clipEnd;
      }

      final top = clipStart.difference(dayStart).inMinutes / 60 * hourHeight;
      final height = (clipEnd.difference(clipStart).inMinutes / 60 * hourHeight)
          .clamp(18.0, double.infinity);

      cluster.add(
        _PlacedEvent(
          event: event,
          top: top,
          height: height,
          column: column,
          columnCount: 1,
        ),
      );
      if (clipEnd.isAfter(clusterEnd)) clusterEnd = clipEnd;
    }
    flushCluster();
    return result;
  }
}

class _PlacedEvent {
  const _PlacedEvent({
    required this.event,
    required this.top,
    required this.height,
    required this.column,
    required this.columnCount,
  });

  final CalendarEvent event;
  final double top;
  final double height;
  final int column;
  final int columnCount;
}

class _TimedEventBlock extends StatelessWidget {
  const _TimedEventBlock({
    required this.event,
    required this.color,
    required this.compact,
    required this.locale,
    required this.onTap,
  });

  final CalendarEvent event;
  final Color color;
  final bool compact;
  final String locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final s = event.localStart;
    final e = event.end.toLocal();
    final timeText =
        '${DateFormat.jm(locale).format(s)} – ${DateFormat.jm(locale).format(e)}';

    return Material(
      color: color.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(FUITokens.radiusXs),
      child: InkWell(
        borderRadius: BorderRadius.circular(FUITokens.radiusXs),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 3, 4, 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusXs),
            border: Border(left: BorderSide(color: color, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                event.title,
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  height: 1.2,
                ),
              ),
              if (!compact)
                Text(
                  timeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.textSecondary,
                    fontSize: 10,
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
// 当前时间线
// ═══════════════════════════════════════════════════════════════════════════

class _NowIndicator extends StatelessWidget {
  const _NowIndicator({
    required this.days,
    required this.gutterWidth,
    required this.columnWidth,
    required this.hourHeight,
  });

  final List<DateTime> days;
  final double gutterWidth;
  final double columnWidth;
  final double hourHeight;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final index = days.indexWhere((d) => _sameDay(d, now));
    if (index == -1) return const SizedBox.shrink();

    final top = (now.hour * 60 + now.minute) / 60 * hourHeight;
    final left = gutterWidth + index * columnWidth;
    const red = Color(0xFFE5484D);

    return Positioned(
      left: left,
      top: top - 4,
      width: columnWidth,
      height: 9,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: red, shape: BoxShape.circle),
          ),
          Expanded(child: Container(height: 2, color: red)),
        ],
      ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
