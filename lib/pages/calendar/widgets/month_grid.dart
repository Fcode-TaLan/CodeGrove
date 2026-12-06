/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// 月视图网格。
///
/// - 周起始日由 [weekStartsOn] 决定（1 = 周一 … 7 = 周日）。
/// - 每格显示日期数字、事件圆点（最多 3 个）与活跃度热力背景。
/// - 今天用主题色实心圆，选中日用描边圆。
class CalendarMonthGrid extends StatelessWidget {
  const CalendarMonthGrid({
    super.key,
    required this.month,
    required this.selectedDay,
    required this.weekStartsOn,
    required this.eventCountOn,
    required this.onDaySelected,
    required this.locale,
    this.pulseCountOn,
  });

  /// 显示的月份（任意一天均可，只取年月）。
  final DateTime month;
  final DateTime selectedDay;

  /// 1 = 周一 … 7 = 周日。
  final int weekStartsOn;

  /// 返回某天的事件数（含多日事件）。
  final int Function(DateTime day) eventCountOn;

  /// 返回某天的活跃度（可选；为 null 时不显示热力）。
  final int Function(DateTime day)? pulseCountOn;

  final ValueChanged<DateTime> onDaySelected;
  final String locale;

  static const double _cellHeight = 46;
  static const int _rows = 6;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final first = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;

    // 网格起始日：first 往前推到 weekStartsOn 对应的星期。
    // Dart weekday: 1=Mon … 7=Sun。
    final offset = (first.weekday - weekStartsOn) % 7;
    final gridStart = first.subtract(Duration(days: offset));

    final today = DateTime.now();
    final weekdayLabels = _weekdayLabels(locale);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FUITokens.gap8,
          FUITokens.gap8,
          FUITokens.gap8,
          FUITokens.gap12,
        ),
        child: Column(
          children: [
            // 星期标题行
            Row(
              children: [
                for (final label in weekdayLabels)
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.textTertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: FUITokens.gap4),
            // 日期网格
            for (var row = 0; row < _rows; row++)
              SizedBox(
                height: _cellHeight,
                child: Row(
                  children: [
                    for (var col = 0; col < 7; col++)
                      Expanded(
                        child: _DayCell(
                          day: gridStart.add(Duration(days: row * 7 + col)),
                          inMonth: _inMonth(
                            gridStart.add(Duration(days: row * 7 + col)),
                            first,
                            daysInMonth,
                          ),
                          isToday: _sameDay(
                            gridStart.add(Duration(days: row * 7 + col)),
                            today,
                          ),
                          isSelected: _sameDay(
                            gridStart.add(Duration(days: row * 7 + col)),
                            selectedDay,
                          ),
                          eventCount: eventCountOn(
                            gridStart.add(Duration(days: row * 7 + col)),
                          ),
                          pulseCount: pulseCountOn?.call(
                            gridStart.add(Duration(days: row * 7 + col)),
                          ),
                          onTap: onDaySelected,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static bool _inMonth(DateTime day, DateTime first, int daysInMonth) {
    return day.year == first.year &&
        day.month == first.month &&
        day.day >= 1 &&
        day.day <= daysInMonth;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 周一 … 周日的短标签，按 [weekStartsOn] 旋转。
  List<String> _weekdayLabels(String locale) {
    // 2024-01-01 是周一，用它生成 7 个本地化短标签。
    final base = DateTime(2024, 1, 1);
    final labels = [
      for (var i = 0; i < 7; i++)
        DateFormat.E(locale).format(base.add(Duration(days: i))),
    ];
    final shift = (weekStartsOn - 1) % 7;
    return [...labels.sublist(shift), ...labels.sublist(0, shift)];
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.eventCount,
    required this.onTap,
    this.pulseCount,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final int eventCount;
  final int? pulseCount;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textColor = !inMonth
        ? colors.textDisabled
        : isToday
        ? colors.textInverse
        : colors.textPrimary;

    // 活跃度热力：按相对强度映射到 0.08 ~ 0.28 的透明度。
    final pulse = pulseCount ?? 0;
    final heatAlpha = pulse <= 0 ? 0.0 : (0.08 + 0.05 * pulse).clamp(0.08, 0.28);

    return Semantics(
      button: true,
      selected: isSelected,
      label: DateFormat.yMd(
        Localizations.localeOf(context).toLanguageTag(),
      ).format(day),
      child: InkWell(
        borderRadius: BorderRadius.circular(FUITokens.radiusSm),
        onTap: () => onTap(day),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: heatAlpha > 0
                  ? colors.primary.withValues(alpha: heatAlpha)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(FUITokens.radiusSm),
              border: isSelected
                  ? Border.all(color: colors.primary, width: 1.5)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isToday ? colors.primary : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${day.day}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: textColor,
                      fontWeight: isToday || isSelected
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(
                  height: 6,
                  child: eventCount > 0
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < eventCount.clamp(1, 3); i++)
                              Container(
                                width: 4,
                                height: 4,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: isToday
                                      ? colors.textInverse
                                      : colors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
