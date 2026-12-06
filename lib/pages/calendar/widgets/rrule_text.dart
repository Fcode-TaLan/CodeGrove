/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:intl/intl.dart';
import 'package:codegrove/l10n/app_localizations.dart';

/// 把 iCalendar RRULE 解析成一句话（例如「每周一、三，共 10 次」）。
///
/// 服务端（ernestdefoe-calendar）直接把用户在表单里选的 RRULE 原样存下来，
/// 常见形态：`FREQ=WEEKLY;BYDAY=MO,WE`、`FREQ=MONTHLY;BYMONTHDAY=15;COUNT=6`、
/// `FREQ=DAILY;INTERVAL=2;UNTIL=20261231T000000Z`。
///
/// 这里只覆盖表单能生成的几种频率（日 / 周 / 月 / 年）与 COUNT / UNTIL /
/// BYDAY / BYMONTHDAY / BYMONTH；遇到无法识别的内容时退回原始字符串，
/// 保证页面上始终有东西可显示。
String describeRrule(AppLocalizations l10n, String rrule, {String? locale}) {
  final parts = _parse(rrule);
  if (parts.isEmpty) return rrule.trim();

  final freq = parts['FREQ']?.toUpperCase();
  final interval = int.tryParse(parts['INTERVAL'] ?? '') ?? 1;
  final base = switch (freq) {
    'DAILY' => interval > 1
        ? l10n.calendarRruleEveryNDays(interval)
        : l10n.calendarRruleDaily,
    'WEEKLY' => _describeWeekly(l10n, parts, interval),
    'MONTHLY' => _describeMonthly(l10n, parts, interval),
    'YEARLY' => interval > 1
        ? l10n.calendarRruleEveryNYears(interval)
        : l10n.calendarRruleYearly,
    _ => null,
  };
  if (base == null) return rrule.trim();

  final suffix = <String>[];
  final count = int.tryParse(parts['COUNT'] ?? '');
  if (count != null && count > 0) {
    suffix.add(l10n.calendarRruleCount(count));
  }
  final until = _parseUntil(parts['UNTIL'], locale);
  if (until != null) {
    suffix.add(l10n.calendarRruleUntil(until));
  }
  if (suffix.isEmpty) return base;
  return '$base · ${suffix.join(' · ')}';
}

/// 周频率：带 BYDAY 时列出星期（「每周一、三」），否则只说「每周」。
String _describeWeekly(
  AppLocalizations l10n,
  Map<String, String> parts,
  int interval,
) {
  final days = _weekdays(parts['BYDAY'], l10n);
  if (days.isEmpty) {
    return interval > 1
        ? l10n.calendarRruleEveryNWeeks(interval)
        : l10n.calendarRruleWeekly;
  }
  final joined = _joinList(days, l10n.localeName);
  return interval > 1
      ? l10n.calendarRruleEveryNWeeksOn(interval, joined)
      : l10n.calendarRruleWeeklyOn(joined);
}

/// 月频率：优先 BYMONTHDAY（「每月 15 日」），其次 BYDAY（「每月第一个周一」）。
String _describeMonthly(
  AppLocalizations l10n,
  Map<String, String> parts,
  int interval,
) {
  final monthDays = _ints(parts['BYMONTHDAY']);
  if (monthDays.isNotEmpty) {
    final joined = _joinList(
      [for (final d in monthDays) l10n.calendarRruleMonthDay(d)],
      l10n.localeName,
    );
    return interval > 1
        ? l10n.calendarRruleEveryNMonthsOn(interval, joined)
        : l10n.calendarRruleMonthlyOn(joined);
  }
  final byDay = parts['BYDAY'];
  if (byDay != null && byDay.trim().isNotEmpty) {
    final first = byDay.split(',').first.trim().toUpperCase();
    final match = RegExp(r'^(-?\d)([A-Z]{2})$').firstMatch(first);
    if (match != null) {
      final ordinal = int.tryParse(match.group(1)!);
      final weekday = _weekdayName(match.group(2)!, l10n);
      if (ordinal != null && weekday != null) {
        final phrase = ordinal < 0
            ? l10n.calendarRruleLastWeekday(weekday)
            : l10n.calendarRruleNthWeekday(ordinal, weekday);
        return interval > 1
            ? l10n.calendarRruleEveryNMonthsOn(interval, phrase)
            : l10n.calendarRruleMonthlyOn(phrase);
      }
    }
  }
  return interval > 1
      ? l10n.calendarRruleEveryNMonths(interval)
      : l10n.calendarRruleMonthly;
}

/// `BYDAY=MO,WE,FR` → 本地化的星期列表（忽略带序号前缀的项）。
List<String> _weekdays(String? raw, AppLocalizations l10n) {
  if (raw == null || raw.trim().isEmpty) return const [];
  final result = <String>[];
  for (final token in raw.split(',')) {
    final name = _weekdayName(token.trim().toUpperCase(), l10n);
    if (name != null) result.add(name);
  }
  return result;
}

String? _weekdayName(String code, AppLocalizations l10n) {
  // RRULE 的 WKST 默认 MO，这里按周一到周日排序展示。
  return switch (code) {
    'MO' => l10n.calendarRruleMonday,
    'TU' => l10n.calendarRruleTuesday,
    'WE' => l10n.calendarRruleWednesday,
    'TH' => l10n.calendarRruleThursday,
    'FR' => l10n.calendarRruleFriday,
    'SA' => l10n.calendarRruleSaturday,
    'SU' => l10n.calendarRruleSunday,
    _ => null,
  };
}

List<int> _ints(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  return [
    for (final token in raw.split(','))
      ?int.tryParse(token.trim()),
  ];
}

/// `UNTIL=20261231T000000Z` → 本地化的日期（按 UTC 解析后转本地）。
String? _parseUntil(String? raw, String? locale) {
  if (raw == null || raw.trim().isEmpty) return null;
  final text = raw.trim();
  final match = RegExp(
    r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z)?)?$',
  ).firstMatch(text);
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final isUtc = match.group(7) == 'Z';
  final date = isUtc
      ? DateTime.utc(year, month, day).toLocal()
      : DateTime(year, month, day);
  final resolvedLocale = locale ?? Intl.getCurrentLocale();
  return DateFormat.yMMMd(resolvedLocale).format(date);
}

/// 按语言的列表习惯拼接（中文用「、」，其余用「, 」）。
String _joinList(List<String> items, String localeName) {
  if (items.isEmpty) return '';
  final separator = localeName.startsWith('zh') || localeName.startsWith('ja')
      ? '、'
      : ', ';
  return items.join(separator);
}

/// `FREQ=WEEKLY;BYDAY=MO,WE` → `{FREQ: WEEKLY, BYDAY: MO,WE}`。
Map<String, String> _parse(String rrule) {
  final text = rrule.trim();
  if (text.isEmpty) return const {};
  final result = <String, String>{};
  for (final segment in text.split(';')) {
    final index = segment.indexOf('=');
    if (index <= 0) continue;
    final key = segment.substring(0, index).trim().toUpperCase();
    final value = segment.substring(index + 1).trim();
    if (key.isEmpty || value.isEmpty) continue;
    result[key] = value;
  }
  return result;
}
