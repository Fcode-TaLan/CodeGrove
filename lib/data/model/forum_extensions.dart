/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/foundation.dart';

import '../json/json_reader.dart';

// ─────────────────────────── ramon-verified ───────────────────────────

/// ramon-verified 的证件类型（`/api` 根属性 `ramonVerifiedDocumentTypes`）。
///
/// 站长在后台配置 `{id, label}` 列表；申请认证时提交的 `documentType`
/// 必须命中其中一项的 id，否则服务端置为 null。
@immutable
class VerifiedDocumentType {
  const VerifiedDocumentType({required this.id, required this.label});

  final String id;
  final String label;

  /// 展示文案：优先站长配置的 label，缺省回退到 id。
  String get displayLabel => label.trim().isEmpty ? id : label.trim();

  factory VerifiedDocumentType.fromJson(Object? raw) {
    if (raw is String) {
      final text = raw.trim();
      return VerifiedDocumentType(id: text, label: text);
    }
    final json = JsonReader(asJsonMap(raw));
    return VerifiedDocumentType(
      id: json.string('id', json.string('value')),
      label: json.string('label', json.string('name', json.string('title'))),
    );
  }

  Map<String, Object?> toCacheMap() => {'id': id, 'label': label};

  factory VerifiedDocumentType.fromCacheMap(Map<Object?, Object?> map) =>
      VerifiedDocumentType.fromJson(map);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VerifiedDocumentType && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);
}

/// ramon-verified 扩展的认证档位（`/api` 根属性 `ramonVerifiedTiers`）。
///
/// 档位由站长在后台配置，例如 `god`（站长）、`up`（认证 UP）、
/// `ckcy`（优秀帖主）。用户资源上的 `verifiedTier` 字段引用这里的 [id]。
@immutable
class VerifiedTier {
  const VerifiedTier({
    required this.id,
    required this.label,
    required this.color,
    this.description = '',
    this.badgeEnabled = false,
    this.badgeSvg = '',
    this.learnMoreUrl = '',
    this.autoGroups = const [],
    this.priority = 0,
  });

  final String id;
  final String label;

  /// 十六进制颜色字符串（如 `#1d9bf0`），可能为空。
  final String color;
  final String description;
  final bool badgeEnabled;
  final String badgeSvg;

  /// 「了解更多」链接（站长配置，可为空）。
  final String learnMoreUrl;

  /// 获得该认证后自动加入的用户组 id（仅后台用，客户端不展示）。
  final List<String> autoGroups;
  final int priority;

  factory VerifiedTier.fromJson(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    return VerifiedTier(
      id: json.string('id'),
      label: json.string('label', json.string('name')),
      color: json.string('color'),
      description: json.string('description'),
      badgeEnabled: json.boolean('badgeEnabled'),
      badgeSvg: json.string('badgeSvg'),
      learnMoreUrl: json.string('learnMoreUrl'),
      autoGroups: [
        for (final item in json.list('autoGroups')) item.toString(),
      ],
      priority: json.integer('priority'),
    );
  }

  Map<String, Object?> toCacheMap() => {
    'id': id,
    'label': label,
    'color': color,
    'description': description,
    'badgeEnabled': badgeEnabled,
    'badgeSvg': badgeSvg,
    'learnMoreUrl': learnMoreUrl,
    'autoGroups': autoGroups,
    'priority': priority,
  };

  factory VerifiedTier.fromCacheMap(Map<Object?, Object?> map) {
    final json = JsonReader(asJsonMap(map));
    return VerifiedTier(
      id: json.string('id'),
      label: json.string('label'),
      color: json.string('color'),
      description: json.string('description'),
      badgeEnabled: json.boolean('badgeEnabled'),
      badgeSvg: json.string('badgeSvg'),
      learnMoreUrl: json.string('learnMoreUrl'),
      autoGroups: [
        for (final item in json.list('autoGroups')) item.toString(),
      ],
      priority: json.integer('priority'),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VerifiedTier &&
          other.id == id &&
          other.label == label &&
          other.color == color &&
          other.description == description &&
          other.badgeEnabled == badgeEnabled &&
          other.badgeSvg == badgeSvg &&
          other.learnMoreUrl == learnMoreUrl &&
          listEquals(other.autoGroups, autoGroups) &&
          other.priority == priority;

  @override
  int get hashCode => Object.hash(
    id,
    label,
    color,
    description,
    badgeEnabled,
    badgeSvg,
    learnMoreUrl,
    Object.hashAll(autoGroups),
    priority,
  );
}

// ─────────────────────────── fof-reactions ───────────────────────────

/// fof-reactions 扩展的单个表情反应（`/api` 的 `included` 中 `type=reactions`）。
///
/// [id] 是服务端主键（字符串形式），帖子资源上的 `reactionCounts` 以它为键，
/// `userReaction` 也是它。[identifier] 是 emoji 标识（如 `thumbsup`），
/// [display] 是站长设置的显示文案（如「赞」）。
@immutable
class ReactionInfo {
  const ReactionInfo({
    required this.id,
    required this.identifier,
    required this.display,
    this.type = 'emoji',
    this.enabled = true,
  });

  final String id;
  final String identifier;
  final String display;

  /// `emoji` 或 `icon`（后者使用 FontAwesome 图标名，本项目暂不支持）。
  final String type;
  final bool enabled;

  bool get isEmoji => type == 'emoji';

  factory ReactionInfo.fromJson(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    return ReactionInfo(
      id: json.string('id'),
      identifier: json.string('identifier'),
      display: json.string('display', json.string('identifier')),
      type: json.string('type', 'emoji'),
      enabled: json.boolean('enabled', true),
    );
  }

  factory ReactionInfo.fromResource(JsonReader attrs, String id) {
    return ReactionInfo(
      id: id,
      identifier: attrs.string('identifier'),
      display: attrs.string('display', attrs.string('identifier')),
      type: attrs.string('type', 'emoji'),
      enabled: attrs.boolean('enabled', true),
    );
  }

  Map<String, Object?> toCacheMap() => {
    'id': id,
    'identifier': identifier,
    'display': display,
    'type': type,
    'enabled': enabled,
  };

  factory ReactionInfo.fromCacheMap(Map<Object?, Object?> map) =>
      ReactionInfo.fromJson(map);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReactionInfo &&
          other.id == id &&
          other.identifier == identifier &&
          other.display == display &&
          other.type == type &&
          other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, identifier, display, type, enabled);
}

// ─────────────────────────── ernestdefoe-calendar ───────────────────────────

/// 事件的 RSVP 状态（ernestdefoe-calendar 只支持「参加」与「感兴趣」两种）。
enum CalendarRsvpStatus {
  going('going'),
  interested('interested');

  const CalendarRsvpStatus(this.value);

  /// 协议中的字符串值。
  final String value;

  /// 解析服务端返回的 `rsvp.mine`。
  ///
  /// 兼容历史别名：`maybe` 视为「感兴趣」；`not_going` / `none` / 空值视为未表态。
  static CalendarRsvpStatus? parse(Object? raw) {
    final text = raw?.toString().trim().toLowerCase() ?? '';
    return switch (text) {
      'going' || 'yes' || 'attending' => CalendarRsvpStatus.going,
      'interested' || 'maybe' => CalendarRsvpStatus.interested,
      _ => null,
    };
  }
}

/// 事件的参与人（`rsvp.attendees.going[]` / `interested[]` 的条目）。
@immutable
class CalendarAttendee {
  const CalendarAttendee({
    required this.userId,
    required this.username,
    this.displayName = '',
    this.avatarUrl = '',
    this.slug = '',
  });

  final int userId;
  final String username;
  final String displayName;
  final String avatarUrl;
  final String slug;

  String get label {
    final name = displayName.trim();
    return name.isNotEmpty ? name : username.trim();
  }

  factory CalendarAttendee.fromJson(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    return CalendarAttendee(
      userId: json.integer('id', json.integer('userId')),
      username: json.string('username'),
      displayName: json.string('displayName'),
      avatarUrl: json.string('avatarUrl'),
      slug: json.string('slug'),
    );
  }
}

/// 事件的参与人分组（每桶最多 60 人）。
@immutable
class CalendarAttendees {
  const CalendarAttendees({
    this.going = const [],
    this.interested = const [],
  });

  final List<CalendarAttendee> going;
  final List<CalendarAttendee> interested;

  bool get isEmpty => going.isEmpty && interested.isEmpty;

  factory CalendarAttendees.fromJson(Object? raw) {
    if (raw is! Map) return const CalendarAttendees();
    final json = JsonReader(asJsonMap(raw));
    return CalendarAttendees(
      going: [
        for (final item in json.list('going')) CalendarAttendee.fromJson(item),
      ],
      interested: [
        for (final item in json.list('interested'))
          CalendarAttendee.fromJson(item),
      ],
    );
  }
}

/// RSVP 操作的返回结果（`POST /api/calendar/events/{id}/rsvp`）。
@immutable
class CalendarRsvpResult {
  const CalendarRsvpResult({
    this.going = 0,
    this.interested = 0,
    this.mine,
    this.attendees = const CalendarAttendees(),
  });

  final int going;
  final int interested;
  final CalendarRsvpStatus? mine;
  final CalendarAttendees attendees;

  int get total => going + interested;

  factory CalendarRsvpResult.fromJson(Object? raw) {
    final root = asJsonMap(raw);
    final data = root['data'] is Map ? asJsonMap(root['data']) : root;
    final json = JsonReader(data);
    return CalendarRsvpResult(
      going: json.integer('going'),
      interested: json.integer('interested'),
      mine: CalendarRsvpStatus.parse(json['mine']),
      attendees: CalendarAttendees.fromJson(json['attendees']),
    );
  }
}

/// 日历事件（`/api/calendar/events`）。
///
/// 服务端返回的是扁平 JSON（非 JSON:API），字段名以 `ernestdefoe/calendar`
/// 的 `EventSerializer::serialize` 为准：
/// `id, title, slug, description, start, end, allDay, timezone, location, url,
/// coverUrl, rrule, recurring, occurrence, category{...}, author{...},
/// discussionId, rsvp{going,interested,mine,attendees}, canEdit, icalUrl,
/// googleUrl`。
///
/// 循环事件会被服务端展开成多条实例，它们共用同一个 [id]，只有
/// `start` / `end` / `occurrence` 不同，因此列表 key 请用 [occurrenceKey]。
@immutable
class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    this.description = '',
    this.allDay = false,
    this.slug = '',
    this.timezone = '',
    this.categoryId,
    this.categoryName = '',
    this.color = '',
    this.rsvpEnabled = false,
    this.goingLabel = '',
    this.interestedLabel = '',
    this.location = '',
    this.url = '',
    this.coverUrl = '',
    this.userId,
    this.username = '',
    this.displayName = '',
    this.avatarUrl = '',
    this.discussionId,
    this.rrule = '',
    this.isRecurring = false,
    this.occurrence,
    this.goingCount = 0,
    this.interestedCount = 0,
    this.myRsvp,
    this.attendees = const CalendarAttendees(),
    this.canEdit = false,
    this.icalUrl = '',
    this.googleUrl = '',
  });

  final int id;
  final String title;
  final String description;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String slug;
  final String timezone;
  final int? categoryId;
  final String categoryName;
  final String color;

  /// 分类是否允许 RSVP（`category.rsvp`）。
  final bool rsvpEnabled;

  /// 分类的自定义按钮文案（`category.goingLabel` / `interestedLabel`）。
  final String goingLabel;
  final String interestedLabel;
  final String location;
  final String url;
  final String coverUrl;
  final int? userId;
  final String username;
  final String displayName;
  final String avatarUrl;
  final int? discussionId;

  /// 原始 RRULE（`FREQ=WEEKLY;BYDAY=MO,WE` 等）。
  final String rrule;
  final bool isRecurring;

  /// 循环实例的序号（非循环事件为 null）。
  final int? occurrence;
  final int goingCount;
  final int interestedCount;
  final CalendarRsvpStatus? myRsvp;
  final CalendarAttendees attendees;

  /// 当前用户是否可以编辑 / 删除该事件。
  final bool canEdit;

  /// 相对路径（`calendar/events/{id}/ical`），需拼上论坛根地址。
  final String icalUrl;
  final String googleUrl;

  /// 参与总人数（「参加」+「感兴趣」）。
  int get rsvpCount => goingCount + interestedCount;

  /// 事件在本地时区的起始日期（用于按日分组）。
  DateTime get localStart => start.toLocal();

  /// 列表 key：循环事件的多个实例共用 [id]，需附带实例序号。
  String get occurrenceKey => occurrence == null ? '$id' : '$id-$occurrence';

  /// 是否为过去的活动（已结束）。
  bool get isPast => end.toLocal().isBefore(DateTime.now());

  /// 「参加」按钮文案（分类未自定义时返回 null，由 UI 使用本地化默认值）。
  String? get goingLabelOrNull {
    final text = goingLabel.trim();
    return text.isEmpty ? null : text;
  }

  String? get interestedLabelOrNull {
    final text = interestedLabel.trim();
    return text.isEmpty ? null : text;
  }

  /// 事件是否与给定日期（本地时区，按天）重叠。
  bool occursOn(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final s = start.toLocal();
    final e = end.toLocal();
    // 全天事件的 end 通常是「次日 00:00」，视为包含当天。
    final effectiveEnd = e.isAfter(s) ? e : s.add(const Duration(minutes: 1));
    return s.isBefore(dayEnd) && effectiveEnd.isAfter(dayStart);
  }

  String get authorLabel {
    final name = displayName.trim();
    if (name.isNotEmpty) return name;
    return username.trim();
  }

  /// 用 RSVP 接口的返回更新本地状态（乐观更新后的校正）。
  CalendarEvent copyWithRsvp(CalendarRsvpResult result) {
    return CalendarEvent(
      id: id,
      title: title,
      description: description,
      start: start,
      end: end,
      allDay: allDay,
      slug: slug,
      timezone: timezone,
      categoryId: categoryId,
      categoryName: categoryName,
      color: color,
      rsvpEnabled: rsvpEnabled,
      goingLabel: goingLabel,
      interestedLabel: interestedLabel,
      location: location,
      url: url,
      coverUrl: coverUrl,
      userId: userId,
      username: username,
      displayName: displayName,
      avatarUrl: avatarUrl,
      discussionId: discussionId,
      rrule: rrule,
      isRecurring: isRecurring,
      occurrence: occurrence,
      goingCount: result.going,
      interestedCount: result.interested,
      myRsvp: result.mine,
      attendees: result.attendees,
      canEdit: canEdit,
      icalUrl: icalUrl,
      googleUrl: googleUrl,
    );
  }

  factory CalendarEvent.fromJson(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    final start = _readDate(json, const [
      'start',
      'startDate',
      'startAt',
      'starts_at',
      'start_date',
    ]);
    var end = _readDate(json, const [
      'end',
      'endDate',
      'endAt',
      'ends_at',
      'end_date',
    ]);
    if (end.isBefore(start)) end = start;
    final category = json['category'];
    final categoryMap = category is Map
        ? JsonReader(asJsonMap(category))
        : null;
    final author = json['author'] ?? json['user'];
    final authorMap = author is Map ? JsonReader(asJsonMap(author)) : null;
    final rsvp = json['rsvp'];
    final rsvpMap = rsvp is Map ? JsonReader(asJsonMap(rsvp)) : null;
    return CalendarEvent(
      id: json.integer('id'),
      title: json.string('title', json.string('name')),
      description: json.string('description', json.string('content')),
      start: start,
      end: end,
      allDay: json.boolean('allDay', json.boolean('all_day')),
      slug: json.string('slug'),
      timezone: json.string('timezone'),
      categoryId: _nullableInt(
        json['categoryId'] ?? json['category_id'] ?? categoryMap?['id'],
      ),
      categoryName: categoryMap?.string('name') ?? json.string('categoryName'),
      color: json.string('color', categoryMap?.string('color') ?? ''),
      rsvpEnabled: categoryMap?.boolean('rsvp') ?? json.boolean('rsvpEnabled'),
      goingLabel:
          categoryMap?.string('goingLabel') ?? json.string('goingLabel'),
      interestedLabel:
          categoryMap?.string('interestedLabel') ??
          json.string('interestedLabel'),
      location: json.string('location'),
      url: json.string('url', json.string('link')),
      coverUrl: json.string('coverUrl', json.string('cover')),
      userId: _nullableInt(
        json['userId'] ?? json['user_id'] ?? authorMap?['id'],
      ),
      username: authorMap?.string('username') ?? json.string('username'),
      displayName:
          authorMap?.string('displayName') ?? json.string('displayName'),
      avatarUrl: authorMap?.string('avatarUrl') ?? json.string('avatarUrl'),
      discussionId: _nullableInt(
        json['discussionId'] ?? json['discussion_id'],
      ),
      rrule: json.string('rrule'),
      isRecurring: json.boolean(
        'recurring',
        json.string('rrule').isNotEmpty,
      ),
      occurrence: _nullableInt(json['occurrence']),
      goingCount:
          rsvpMap?.integer('going') ??
          json.integer('goingCount', json.integer('rsvpCount')),
      interestedCount:
          rsvpMap?.integer('interested') ?? json.integer('interestedCount'),
      myRsvp: CalendarRsvpStatus.parse(
        rsvpMap?['mine'] ?? json['userRsvp'] ?? json['myRsvp'],
      ),
      attendees: CalendarAttendees.fromJson(rsvpMap?['attendees']),
      canEdit: json.boolean('canEdit'),
      icalUrl: json.string('icalUrl'),
      googleUrl: json.string('googleUrl'),
    );
  }

  static DateTime _readDate(JsonReader json, List<String> keys) {
    return _readOptionalDate(json, keys) ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  static DateTime? _readOptionalDate(JsonReader json, List<String> keys) {
    for (final key in keys) {
      if (!json.contains(key)) continue;
      final value = json[key];
      if (value == null) continue;
      if (value is num) {
        // 兼容 Unix 秒 / 毫秒时间戳。
        final ms = value > 100000000000 ? value.toInt() : value.toInt() * 1000;
        return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
      }
      final parsed = DateTime.tryParse(value.toString());
      if (parsed != null) return parsed.toLocal();
    }
    return null;
  }

  static int? _nullableInt(Object? value) {
    if (value == null) return null;
    final parsed = JsonValue.asInt(value, -1);
    return parsed < 0 ? null : parsed;
  }
}

/// 日历分类（`/api/calendar/categories`，也内嵌在事件响应的 `categories` 中）。
@immutable
class CalendarCategory {
  const CalendarCategory({
    required this.id,
    required this.name,
    this.slug = '',
    this.color = '',
    this.rsvpEnabled = false,
    this.goingLabel = '',
    this.interestedLabel = '',
  });

  final int id;
  final String name;
  final String slug;
  final String color;

  /// 该分类下的事件是否允许 RSVP。
  final bool rsvpEnabled;
  final String goingLabel;
  final String interestedLabel;

  factory CalendarCategory.fromJson(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    return CalendarCategory(
      id: json.integer('id'),
      name: json.string('name', json.string('title')),
      slug: json.string('slug'),
      color: json.string('color'),
      rsvpEnabled: json.boolean('rsvp', json.boolean('rsvpEnabled')),
      goingLabel: json.string('goingLabel'),
      interestedLabel: json.string('interestedLabel'),
    );
  }
}

/// 事件列表接口的返回（`GET /api/calendar/events`）：事件 + 分类。
@immutable
class CalendarEventsResult {
  const CalendarEventsResult({
    this.events = const [],
    this.categories = const [],
  });

  final List<CalendarEvent> events;
  final List<CalendarCategory> categories;
}

/// 「那年今日」的一条回忆（`GET /api/calendar/onthisday`）。
///
/// 指向往年同一天发布的帖子。
@immutable
class CalendarMemory {
  const CalendarMemory({
    required this.id,
    required this.title,
    this.slug = '',
    this.createdAt,
    this.yearsAgo = 0,
    this.commentCount = 0,
    this.participantCount = 0,
  });

  /// 帖子 id。
  final int id;
  final String title;
  final String slug;
  final DateTime? createdAt;

  /// 距今多少年。
  final int yearsAgo;
  final int commentCount;
  final int participantCount;

  factory CalendarMemory.fromJson(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    final rawCreated = json['createdAt'];
    return CalendarMemory(
      id: json.integer('id'),
      title: json.string('title'),
      slug: json.string('slug'),
      createdAt: rawCreated == null
          ? null
          : DateTime.tryParse(rawCreated.toString())?.toLocal(),
      yearsAgo: json.integer('yearsAgo'),
      commentCount: json.integer('commentCount'),
      participantCount: json.integer('participantCount'),
    );
  }
}

/// 某位用户的活跃度热力图（`GET /api/calendar/activity/{userId}`）。
@immutable
class CalendarUserActivity {
  const CalendarUserActivity({
    this.userId = 0,
    this.days = const {},
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.total = 0,
    this.activeDays = 0,
    this.max = 0,
  });

  final int userId;

  /// 以 `yyyy-MM-dd` 为键、当日活动数为值。
  final Map<String, int> days;
  final int currentStreak;
  final int longestStreak;
  final int total;
  final int activeDays;
  final int max;

  bool get isEmpty => days.isEmpty;

  factory CalendarUserActivity.fromJson(Object? raw) {
    final root = asJsonMap(raw);
    final data = root['data'] is Map ? asJsonMap(root['data']) : root;
    final json = JsonReader(data);
    final streak = json['streak'];
    final streakMap = streak is Map ? JsonReader(asJsonMap(streak)) : null;
    final days = <String, int>{};
    final rawDays = json['days'];
    if (rawDays is Map) {
      rawDays.forEach((key, value) {
        days[key.toString()] = JsonValue.asInt(value);
      });
    }
    return CalendarUserActivity(
      userId: json.integer('userId'),
      days: days,
      currentStreak: streakMap?.integer('current') ?? json.integer('current'),
      longestStreak: streakMap?.integer('longest') ?? json.integer('longest'),
      total: json.integer('total'),
      activeDays: json.integer('activeDays'),
      max: json.integer('max'),
    );
  }
}

/// 日历「活跃度」统计（`/api/calendar/pulse`）。
///
/// [days] 以 `yyyy-MM-dd` 为键、当日活动数为值；[leaders] 是最活跃用户。
@immutable
class CalendarPulse {
  const CalendarPulse({
    this.days = const {},
    this.total = 0,
    this.max = 0,
    this.leaders = const [],
  });

  final Map<String, int> days;
  final int total;
  final int max;
  final List<CalendarPulseLeader> leaders;

  bool get isEmpty => days.isEmpty && leaders.isEmpty;

  int countOn(DateTime day) {
    final key =
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    return days[key] ?? 0;
  }

  factory CalendarPulse.fromJson(Object? raw) {
    final root = asJsonMap(raw);
    final data = root['data'] is Map ? asJsonMap(root['data']) : root;
    final json = JsonReader(data);
    final days = <String, int>{};
    final rawDays = json['days'];
    if (rawDays is Map) {
      rawDays.forEach((key, value) {
        days[key.toString()] = JsonValue.asInt(value);
      });
    }
    return CalendarPulse(
      days: days,
      total: json.integer('total'),
      max: json.integer('max'),
      leaders: [
        for (final item in json.list('leaders'))
          CalendarPulseLeader.fromJson(item),
      ],
    );
  }
}

@immutable
class CalendarPulseLeader {
  const CalendarPulseLeader({
    required this.userId,
    required this.username,
    required this.displayName,
    this.avatarUrl = '',
    this.slug = '',
    this.count = 0,
  });

  final int userId;
  final String username;
  final String displayName;
  final String avatarUrl;
  final String slug;
  final int count;

  String get label {
    final name = displayName.trim();
    return name.isNotEmpty ? name : username;
  }

  factory CalendarPulseLeader.fromJson(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    return CalendarPulseLeader(
      userId: json.integer('userId', json.integer('id')),
      username: json.string('username'),
      displayName: json.string('displayName'),
      avatarUrl: json.string('avatarUrl'),
      slug: json.string('slug'),
      count: json.integer('count'),
    );
  }
}

/// 日历「纪念日 / 生日」（`/api/calendar/celebrations`）。
@immutable
class CalendarCelebration {
  const CalendarCelebration({
    required this.userId,
    required this.username,
    required this.displayName,
    this.avatarUrl = '',
    this.type = 'birthday',
    this.date,
    this.years = 0,
  });

  final int userId;
  final String username;
  final String displayName;
  final String avatarUrl;

  /// `birthday`（生日）或 `anniversary`（注册周年）。
  final String type;
  final DateTime? date;
  final int years;

  bool get isBirthday => type == 'birthday';

  String get label {
    final name = displayName.trim();
    return name.isNotEmpty ? name : username;
  }

  factory CalendarCelebration.fromJson(Object? raw) {
    final json = JsonReader(asJsonMap(raw));
    final user = json['user'];
    final userMap = user is Map ? JsonReader(asJsonMap(user)) : null;
    final rawDate = json['date'] ?? json['birthday'] ?? json['joinedAt'];
    return CalendarCelebration(
      userId: json.integer('userId', userMap?.integer('id') ?? 0),
      username: userMap?.string('username') ?? json.string('username'),
      displayName:
          userMap?.string('displayName') ?? json.string('displayName'),
      avatarUrl: userMap?.string('avatarUrl') ?? json.string('avatarUrl'),
      type: json.string('type', 'birthday'),
      date: rawDate == null ? null : DateTime.tryParse(rawDate.toString()),
      years: json.integer('years', json.integer('age')),
    );
  }
}

/// 日历数据快照（事件 + 分类 + 活跃度 + 纪念日）。
@immutable
class CalendarSnapshot {
  const CalendarSnapshot({
    this.events = const [],
    this.categories = const [],
    this.pulse = const CalendarPulse(),
    this.memories = const [],
    this.celebrations = const [],
    this.eventsLoaded = false,
  });

  final List<CalendarEvent> events;
  final List<CalendarCategory> categories;
  final CalendarPulse pulse;

  /// 「那年今日」回忆（往年同一天发布的帖子）。
  final List<CalendarMemory> memories;
  final List<CalendarCelebration> celebrations;

  /// 事件列表是否已成功加载（用于区分「空」与「加载失败」）。
  final bool eventsLoaded;

  CalendarCategory? categoryOf(int? id) {
    if (id == null) return null;
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  /// 某天的事件（按开始时间排序）。
  List<CalendarEvent> eventsOn(DateTime day) {
    final result = [
      for (final event in events)
        if (event.occursOn(day)) event,
    ]..sort((a, b) => a.start.compareTo(b.start));
    return result;
  }

  /// 某天的事件数（含多日事件）。
  int eventCountOn(DateTime day) => eventsOn(day).length;

  /// 事件按本地日期分组。
  Map<DateTime, List<CalendarEvent>> get eventsByDay {
    final result = <DateTime, List<CalendarEvent>>{};
    for (final event in events) {
      final s = event.localStart;
      final key = DateTime(s.year, s.month, s.day);
      result.putIfAbsent(key, () => []).add(event);
    }
    for (final list in result.values) {
      list.sort((a, b) => a.start.compareTo(b.start));
    }
    return result;
  }

  /// 即将到来的事件（从 [from] 开始，按时间排序）。
  List<CalendarEvent> upcoming(DateTime from, {int limit = 20}) {
    final result = [
      for (final event in events)
        if (!event.end.toLocal().isBefore(from)) event,
    ]..sort((a, b) => a.start.compareTo(b.start));
    return result.length > limit ? result.sublist(0, limit) : result;
  }

  /// 按 [occurrenceKey] 查找事件（循环事件的多个实例共用 id）。
  CalendarEvent? eventByKey(String key) {
    for (final event in events) {
      if (event.occurrenceKey == key) return event;
    }
    return null;
  }

  /// 替换与 [key]（[CalendarEvent.occurrenceKey]）匹配的事件，其余保持不变。
  ///
  /// 找不到时原样返回，用于 RSVP / 编辑后的本地同步。
  CalendarSnapshot replaceEvent(String key, CalendarEvent replacement) {
    var changed = false;
    final next = <CalendarEvent>[];
    for (final event in events) {
      if (event.occurrenceKey == key) {
        next.add(replacement);
        changed = true;
      } else {
        next.add(event);
      }
    }
    if (!changed) return this;
    return CalendarSnapshot(
      events: next,
      categories: categories,
      pulse: pulse,
      memories: memories,
      celebrations: celebrations,
      eventsLoaded: eventsLoaded,
    );
  }

  /// 移除与 [key] 匹配的事件（删除后的本地同步）。
  CalendarSnapshot removeEvent(String key) {
    final next = <CalendarEvent>[
      for (final event in events)
        if (event.occurrenceKey != key) event,
    ];
    if (next.length == events.length) return this;
    return CalendarSnapshot(
      events: next,
      categories: categories,
      pulse: pulse,
      memories: memories,
      celebrations: celebrations,
      eventsLoaded: eventsLoaded,
    );
  }
}

// ─────────────────────────── fof-links ───────────────────────────

/// fof-links 扩展的导航链接（`/api` 的 `included` 中 `type=links`）。
///
/// fof-links 把链接作为 side-loaded 资源放在 `included` 里，根属性只有
/// `links.set => null`（没有可用信息），因此必须从 `included` 读取。
/// 链接支持二级菜单：子链接通过 `parent` 关系指向父链接；父链接的
/// `url` 可以为空（纯分组标题）。
///
/// [url] 可能是站内地址（如 `https://codegrove.vip/p/fadian`，指向
/// fof-pages 的页面）或外部地址；[isInternal] 是站长在后台勾选的
/// 「站内链接」标记，但实际数据里指向本站的链接也可能为 false，
/// 因此判断是否站内应结合 [url] 的 host 与论坛地址比较。
@immutable
class ForumLink {
  const ForumLink({
    required this.id,
    required this.title,
    this.icon = '',
    this.url = '',
    this.position = 0,
    this.isInternal = false,
    this.isNewTab = false,
    this.useRelMe = false,
    this.isChild = false,
    this.parentId,
  });

  final String id;
  final String title;

  /// FontAwesome 图标类名（如 `fas fa-star`），客户端无法直接渲染，
  /// 仅用于推断语义图标；为空时使用通用链接图标。
  final String icon;
  final String url;
  final int position;
  final bool isInternal;
  final bool isNewTab;
  final bool useRelMe;
  final bool isChild;
  final String? parentId;

  /// 是否为纯分组标题（无地址，仅用于收纳子链接）。
  bool get isGroup => url.trim().isEmpty;

  /// 若链接指向 fof-pages 页面，返回页面 slug；否则返回 null。
  ///
  /// 识别两种形式：相对路径 `/p/<slug>` 与绝对地址中以 `/p/<slug>` 结尾
  /// 的路径（如 `https://codegrove.vip/p/fadian`）。是否属于本站由
  /// 调用方结合论坛地址判断，这里只做路径识别。
  String? get pageSlug {
    final raw = url.trim();
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length != 2 || segments.first != 'p') return null;
    final slug = segments[1].trim();
    return slug.isEmpty ? null : slug;
  }

  /// 是否为站内地址（相对路径，或 host 与 [forumHost] 相同）。
  bool isSameSite(String forumHost) {
    final raw = url.trim();
    if (raw.isEmpty) return false;
    final uri = Uri.tryParse(raw);
    if (uri == null) return false;
    if (!uri.hasScheme && !uri.hasAuthority) return true;
    final host = uri.host.toLowerCase();
    final base = forumHost.toLowerCase();
    if (base.isEmpty) return false;
    return host == base || host.endsWith('.$base');
  }

  factory ForumLink.fromResource(
    JsonReader attrs,
    String id, {
    String? parentId,
  }) {
    return ForumLink(
      id: id,
      title: attrs.string('title'),
      icon: attrs.string('icon'),
      url: attrs.string('url'),
      position: attrs.integer('position'),
      isInternal: attrs.boolean('isInternal'),
      isNewTab: attrs.boolean('isNewtab'),
      useRelMe: attrs.boolean('useRelMe'),
      isChild: attrs.boolean('isChild'),
      parentId: parentId,
    );
  }

  Map<String, Object?> toCacheMap() => {
    'id': id,
    'title': title,
    'icon': icon,
    'url': url,
    'position': position,
    'isInternal': isInternal,
    'isNewTab': isNewTab,
    'useRelMe': useRelMe,
    'isChild': isChild,
    'parentId': parentId,
  };

  factory ForumLink.fromCacheMap(Map<Object?, Object?> map) {
    final json = JsonReader(asJsonMap(map));
    return ForumLink(
      id: json.string('id'),
      title: json.string('title'),
      icon: json.string('icon'),
      url: json.string('url'),
      position: json.integer('position'),
      isInternal: json.boolean('isInternal'),
      isNewTab: json.boolean('isNewTab'),
      useRelMe: json.boolean('useRelMe'),
      isChild: json.boolean('isChild'),
      parentId: json.contains('parentId') && json['parentId'] != null
          ? json.string('parentId')
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ForumLink &&
          other.id == id &&
          other.title == title &&
          other.icon == icon &&
          other.url == url &&
          other.position == position &&
          other.isInternal == isInternal &&
          other.isNewTab == isNewTab &&
          other.useRelMe == useRelMe &&
          other.isChild == isChild &&
          other.parentId == parentId;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    icon,
    url,
    position,
    isInternal,
    isNewTab,
    useRelMe,
    isChild,
    parentId,
  );
}

/// fof-links 链接的树形结构：顶级链接 + 其子链接。
@immutable
class ForumLinkNode {
  const ForumLinkNode({required this.link, this.children = const []});

  final ForumLink link;
  final List<ForumLink> children;

  bool get hasChildren => children.isNotEmpty;
}

// ─────────────────────────── fof-pages ───────────────────────────

/// fof-pages 扩展的自定义页面（`/api/pages`）。
@immutable
class ForumPage {
  const ForumPage({
    required this.id,
    required this.title,
    required this.slug,
    this.content = '',
    this.contentHtml = '',
    this.isHtml = false,
    this.isRestricted = false,
    this.isHidden = false,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String title;
  final String slug;

  /// 原始内容（Markdown 或 HTML，取决于 [isHtml]）。
  final String content;

  /// 服务端渲染后的 HTML（fof-pages 新版本提供）。
  final String contentHtml;
  final bool isHtml;
  final bool isRestricted;
  final bool isHidden;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 优先使用服务端渲染结果，否则回退到原始内容。
  String get renderHtml => contentHtml.trim().isNotEmpty ? contentHtml : content;

  factory ForumPage.fromResource(JsonReader attrs, int id) {
    return ForumPage(
      id: id,
      title: attrs.string('title'),
      slug: attrs.string('slug'),
      content: attrs.string('content'),
      contentHtml: attrs.string('contentHtml'),
      isHtml: attrs.boolean('isHtml'),
      isRestricted: attrs.boolean('isRestricted'),
      isHidden: attrs.boolean('isHidden'),
      createdAt: attrs.contains('createdAt')
          ? DateTime.tryParse(attrs.string('createdAt'))
          : null,
      updatedAt: attrs.contains('updatedAt')
          ? DateTime.tryParse(attrs.string('updatedAt'))
          : null,
    );
  }
}

// ─────────────────────────── 扩展开关 ───────────────────────────

/// 论坛 `/api` 根属性中各扩展的开关与配置。
///
/// 这些字段由各扩展通过 `ForumAttributes` / `ApiSerializer` 注入，
/// 客户端据此决定「更多」页显示哪些入口、帖子详情显示哪些操作。
@immutable
class ForumExtensionFlags {
  const ForumExtensionFlags({
    this.verifiedTiers = const [],
    this.showVerifiedTooltip = true,
    this.verifiedRequestsOpen = true,
    this.verifiedRequireDocument = false,
    this.verifiedDocumentTypes = const [],
    this.turnstileSiteKey = '',
    this.turnstileSignup = false,
    this.turnstileSignin = false,
    this.turnstileForgot = false,
    this.calendarEnabled = false,
    this.calendarDefaultView = 'month',
    this.calendarWeekStartsOn = 1,
    this.calendarShowIndexWidget = false,
    this.calendarIndexWidgetCount = 3,
    this.calendarShowPulseWidget = false,
    this.calendarShowMemoriesWidget = false,
    this.calendarShowCelebrationsWidget = false,
    this.calendarLocationMode = 'off',
    this.calendarPostsAsEvents = false,
    this.calendarHideNavLink = false,
    this.canManageCalendar = false,
    this.canCreateCalendarEvent = false,
    this.calendarCoverUploads = false,
    this.calendarDateOrder = 'auto',
    this.pagesEnabled = false,
    this.pagesHome,
    this.links = const [],
    this.userBioMaxLength = 0,
    this.userBioMaxLines = 0,
    this.bestAnswerShowMaxLines = 0,
    this.showBestAnswerFilterUi = false,
    this.useAlternativeBestAnswerUi = false,
    this.reactionsAllowAnonymous = false,
    this.reactionsCdnUrl = '',
    this.reactions = const [],
    this.emojiCdn = '',
    this.digestDaily = false,
    this.digestWeekly = false,
    this.digestMonthly = false,
    this.referralRequired = false,
    this.referralEnabled = false,
    this.nicknameDriver = false,
    this.setNicknameOnRegistration = false,
    this.randomizeUsernameOnRegistration = false,
    this.notificationHubEnabled = false,
    this.twoFactorEnabled = false,
    this.canUpload = false,
    this.canDownload = false,
  });

  final List<VerifiedTier> verifiedTiers;
  final bool showVerifiedTooltip;

  /// 是否接受新的认证申请（`ramonVerifiedRequestsOpen`）。
  /// 关闭时服务端会以 422 `status=requests_closed` 拒绝提交。
  final bool verifiedRequestsOpen;

  /// 申请认证是否必须上传证件（`ramonVerifiedRequireDocument`）。
  final bool verifiedRequireDocument;

  /// 站长配置的证件类型白名单（`ramonVerifiedDocumentTypes`），
  /// 提交的 `documentType` 必须命中其中一项的 id，否则服务端置为 null。
  final List<VerifiedDocumentType> verifiedDocumentTypes;

  // flectar-turnstile
  final String turnstileSiteKey;
  final bool turnstileSignup;
  final bool turnstileSignin;
  final bool turnstileForgot;

  // ernestdefoe-calendar
  final bool calendarEnabled;
  final String calendarDefaultView;
  final int calendarWeekStartsOn;
  final bool calendarShowIndexWidget;
  final int calendarIndexWidgetCount;
  final bool calendarShowPulseWidget;
  final bool calendarShowMemoriesWidget;
  final bool calendarShowCelebrationsWidget;
  final String calendarLocationMode;
  final bool calendarPostsAsEvents;
  final bool calendarHideNavLink;
  final bool canManageCalendar;
  final bool canCreateCalendarEvent;
  final bool calendarCoverUploads;
  final String calendarDateOrder;

  // fof-pages
  final bool pagesEnabled;
  final String? pagesHome;

  // fof-links
  /// 导航链接（顶级 + 子级混排，按 [position] 排序）。
  /// 用 [linkTree] 获取按父子关系归组的树形结构。
  final List<ForumLink> links;

  // fof-user-bio
  final int userBioMaxLength;
  final int userBioMaxLines;

  // fof-best-answer
  final int bestAnswerShowMaxLines;
  final bool showBestAnswerFilterUi;
  final bool useAlternativeBestAnswerUi;

  // fof-reactions
  final bool reactionsAllowAnonymous;
  final String reactionsCdnUrl;
  final List<ReactionInfo> reactions;

  // flarum-emoji
  final String emojiCdn;

  // ernestdefoe-digest-mail
  final bool digestDaily;
  final bool digestWeekly;
  final bool digestMonthly;

  // linkrobins-referral
  final bool referralRequired;
  final bool referralEnabled;

  // flarum-nicknames
  final bool nicknameDriver;
  final bool setNicknameOnRegistration;
  final bool randomizeUsernameOnRegistration;

  // huseyinfiliz-notificationhub / ianm-twofactor
  final bool notificationHubEnabled;
  final bool twoFactorEnabled;

  // fof-upload
  final bool canUpload;
  final bool canDownload;

  bool get hasTurnstile => turnstileSiteKey.trim().isNotEmpty;
  bool get hasVerifiedTiers => verifiedTiers.isNotEmpty;
  bool get hasReactions => reactions.isNotEmpty;
  bool get hasDigest => digestDaily || digestWeekly || digestMonthly;
  bool get hasUserBio => userBioMaxLength > 0;
  bool get hasLinks => links.isNotEmpty;

  /// 指向 fof-pages 页面的站内链接（`/p/<slug>`）。
  ///
  /// fof-links 常被站长用来给自定义页面做导航入口，这类链接的地址形如
  /// `https://forum.example/p/about`。客户端据此把链接路由到
  /// [PageReaderPage] 而不是外部浏览器。
  Iterable<ForumLink> get pageLinks => links.where((link) {
    final slug = link.pageSlug;
    return slug != null && slug.isNotEmpty;
  });

  /// 链接树：顶级链接按 position 排序，各自携带按 position 排序的子链接。
  ///
  /// 子链接的父级若不在列表中（数据不一致），则提升为顶级显示，
  /// 保证任何链接都不会被静默丢弃。
  List<ForumLinkNode> get linkTree {
    final byId = {for (final link in links) link.id: link};
    final childrenOf = <String, List<ForumLink>>{};
    final roots = <ForumLink>[];
    for (final link in links) {
      final parentId = link.parentId;
      if (parentId != null && byId.containsKey(parentId)) {
        childrenOf.putIfAbsent(parentId, () => []).add(link);
      } else {
        roots.add(link);
      }
    }
    int byPosition(ForumLink a, ForumLink b) {
      final c = a.position.compareTo(b.position);
      return c != 0 ? c : a.title.compareTo(b.title);
    }

    roots.sort(byPosition);
    return [
      for (final root in roots)
        ForumLinkNode(
          link: root,
          children: [...?childrenOf[root.id]]..sort(byPosition),
        ),
    ];
  }

  /// 当前是否可以提交认证申请（站长开放申请入口）。
  bool get canSubmitVerificationRequest => verifiedRequestsOpen;

  /// 申请认证是否需要先上传证件。
  bool get needsVerificationDocument =>
      verifiedRequireDocument && verifiedDocumentTypes.isNotEmpty;

  VerifiedTier? verifiedTier(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final tier in verifiedTiers) {
      if (tier.id == id) return tier;
    }
    return null;
  }

  ReactionInfo? reaction(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final reaction in reactions) {
      if (reaction.id == id) return reaction;
    }
    return null;
  }

  ReactionInfo? reactionByIdentifier(String? identifier) {
    if (identifier == null || identifier.isEmpty) return null;
    for (final reaction in reactions) {
      if (reaction.identifier == identifier) return reaction;
    }
    return null;
  }

  Map<String, Object?> toCacheMap() => {
    'verifiedTiers': [for (final tier in verifiedTiers) tier.toCacheMap()],
    'showVerifiedTooltip': showVerifiedTooltip,
    'verifiedRequestsOpen': verifiedRequestsOpen,
    'verifiedRequireDocument': verifiedRequireDocument,
    'verifiedDocumentTypes': [
      for (final type in verifiedDocumentTypes) type.toCacheMap(),
    ],
    'turnstileSiteKey': turnstileSiteKey,
    'turnstileSignup': turnstileSignup,
    'turnstileSignin': turnstileSignin,
    'turnstileForgot': turnstileForgot,
    'calendarEnabled': calendarEnabled,
    'calendarDefaultView': calendarDefaultView,
    'calendarWeekStartsOn': calendarWeekStartsOn,
    'calendarShowIndexWidget': calendarShowIndexWidget,
    'calendarIndexWidgetCount': calendarIndexWidgetCount,
    'calendarShowPulseWidget': calendarShowPulseWidget,
    'calendarShowMemoriesWidget': calendarShowMemoriesWidget,
    'calendarShowCelebrationsWidget': calendarShowCelebrationsWidget,
    'calendarLocationMode': calendarLocationMode,
    'calendarPostsAsEvents': calendarPostsAsEvents,
    'calendarHideNavLink': calendarHideNavLink,
    'canManageCalendar': canManageCalendar,
    'canCreateCalendarEvent': canCreateCalendarEvent,
    'calendarCoverUploads': calendarCoverUploads,
    'calendarDateOrder': calendarDateOrder,
    'pagesEnabled': pagesEnabled,
    'pagesHome': pagesHome,
    'links': [for (final link in links) link.toCacheMap()],
    'userBioMaxLength': userBioMaxLength,
    'userBioMaxLines': userBioMaxLines,
    'bestAnswerShowMaxLines': bestAnswerShowMaxLines,
    'showBestAnswerFilterUi': showBestAnswerFilterUi,
    'useAlternativeBestAnswerUi': useAlternativeBestAnswerUi,
    'reactionsAllowAnonymous': reactionsAllowAnonymous,
    'reactionsCdnUrl': reactionsCdnUrl,
    'reactions': [for (final r in reactions) r.toCacheMap()],
    'emojiCdn': emojiCdn,
    'digestDaily': digestDaily,
    'digestWeekly': digestWeekly,
    'digestMonthly': digestMonthly,
    'referralRequired': referralRequired,
    'referralEnabled': referralEnabled,
    'nicknameDriver': nicknameDriver,
    'setNicknameOnRegistration': setNicknameOnRegistration,
    'randomizeUsernameOnRegistration': randomizeUsernameOnRegistration,
    'notificationHubEnabled': notificationHubEnabled,
    'twoFactorEnabled': twoFactorEnabled,
    'canUpload': canUpload,
    'canDownload': canDownload,
  };

  factory ForumExtensionFlags.fromCacheMap(Map<Object?, Object?> map) {
    final json = JsonReader(asJsonMap(map));
    return ForumExtensionFlags(
      verifiedTiers: [
        for (final item in json.list('verifiedTiers'))
          if (item is Map) VerifiedTier.fromCacheMap(item),
      ],
      showVerifiedTooltip: json.boolean('showVerifiedTooltip', true),
      verifiedRequestsOpen: json.boolean('verifiedRequestsOpen', true),
      verifiedRequireDocument: json.boolean('verifiedRequireDocument'),
      verifiedDocumentTypes: [
        for (final item in json.list('verifiedDocumentTypes'))
          VerifiedDocumentType.fromCacheMap(asJsonMap(item)),
      ],
      turnstileSiteKey: json.string('turnstileSiteKey'),
      turnstileSignup: json.boolean('turnstileSignup'),
      turnstileSignin: json.boolean('turnstileSignin'),
      turnstileForgot: json.boolean('turnstileForgot'),
      calendarEnabled: json.boolean('calendarEnabled'),
      calendarDefaultView: json.string('calendarDefaultView', 'month'),
      calendarWeekStartsOn: json.integer('calendarWeekStartsOn', 1),
      calendarShowIndexWidget: json.boolean('calendarShowIndexWidget'),
      calendarIndexWidgetCount: json.integer('calendarIndexWidgetCount', 3),
      calendarShowPulseWidget: json.boolean('calendarShowPulseWidget'),
      calendarShowMemoriesWidget: json.boolean('calendarShowMemoriesWidget'),
      calendarShowCelebrationsWidget: json.boolean(
        'calendarShowCelebrationsWidget',
      ),
      calendarLocationMode: json.string('calendarLocationMode', 'off'),
      calendarPostsAsEvents: json.boolean('calendarPostsAsEvents'),
      calendarHideNavLink: json.boolean('calendarHideNavLink'),
      canManageCalendar: json.boolean('canManageCalendar'),
      canCreateCalendarEvent: json.boolean('canCreateCalendarEvent'),
      calendarCoverUploads: json.boolean('calendarCoverUploads'),
      calendarDateOrder: json.string('calendarDateOrder', 'auto'),
      pagesEnabled: json.boolean('pagesEnabled'),
      pagesHome: json.contains('pagesHome')
          ? json.string('pagesHome')
          : null,
      links: [
        for (final item in json.list('links'))
          if (item is Map) ForumLink.fromCacheMap(item),
      ],
      userBioMaxLength: json.integer('userBioMaxLength'),
      userBioMaxLines: json.integer('userBioMaxLines'),
      bestAnswerShowMaxLines: json.integer('bestAnswerShowMaxLines'),
      showBestAnswerFilterUi: json.boolean('showBestAnswerFilterUi'),
      useAlternativeBestAnswerUi: json.boolean('useAlternativeBestAnswerUi'),
      reactionsAllowAnonymous: json.boolean('reactionsAllowAnonymous'),
      reactionsCdnUrl: json.string('reactionsCdnUrl'),
      reactions: [
        for (final item in json.list('reactions'))
          if (item is Map) ReactionInfo.fromCacheMap(item),
      ],
      emojiCdn: json.string('emojiCdn'),
      digestDaily: json.boolean('digestDaily'),
      digestWeekly: json.boolean('digestWeekly'),
      digestMonthly: json.boolean('digestMonthly'),
      referralRequired: json.boolean('referralRequired'),
      referralEnabled: json.boolean('referralEnabled'),
      nicknameDriver: json.boolean('nicknameDriver'),
      setNicknameOnRegistration: json.boolean('setNicknameOnRegistration'),
      randomizeUsernameOnRegistration: json.boolean(
        'randomizeUsernameOnRegistration',
      ),
      notificationHubEnabled: json.boolean('notificationHubEnabled'),
      twoFactorEnabled: json.boolean('twoFactorEnabled'),
      canUpload: json.boolean('canUpload'),
      canDownload: json.boolean('canDownload'),
    );
  }

  /// 从论坛 `/api` 根文档的 `attributes` 与 `included` 解析扩展开关。
  ///
  /// [attrs] 是 `forums` 资源的属性；[included] 是文档的 `included` 资源，
  /// 用于读取 side-loaded 资源：`reactions`（fof-reactions）与 `links`
  /// （fof-links）。每个资源以 `(type, id, attributes, relationships)` 传入，
  /// 避免模型层依赖 API 层类型。
  factory ForumExtensionFlags.fromForumDocument(
    JsonReader attrs, {
    Iterable<
      (String, String, Map<String, Object?>, Map<String, Object?>)
    >
    included = const [],
  }) {
    final reactions = <ReactionInfo>[];
    final links = <ForumLink>[];
    for (final (type, id, attributes, relationships) in included) {
      if (id.isEmpty) continue;
      if (type == 'reactions') {
        reactions.add(ReactionInfo.fromResource(JsonReader(attributes), id));
      } else if (type == 'links') {
        links.add(
          ForumLink.fromResource(
            JsonReader(attributes),
            id,
            parentId: _relationshipId(relationships, 'parent'),
          ),
        );
      }
    }

    final digest = JsonReader(attrs.map('digestAllowedFrequencies'));
    final turnstile = JsonReader(attrs.map('flectar-turnstile'));
    final calendar = _prefixed(attrs, 'ernestdefoe-calendar.');
    final bio = _prefixed(attrs, 'fof-user-bio.');
    final bestAnswer = _prefixed(attrs, 'fof-best-answer.');
    final upload = _prefixed(attrs, 'fof-upload.');

    return ForumExtensionFlags(
      verifiedTiers: [
        for (final item in attrs.list('ramonVerifiedTiers'))
          VerifiedTier.fromJson(item),
      ],
      showVerifiedTooltip: attrs.boolean('ramonVerifiedShowTooltip', true),
      verifiedRequestsOpen: attrs.boolean('ramonVerifiedRequestsOpen', true),
      verifiedRequireDocument: attrs.boolean('ramonVerifiedRequireDocument'),
      verifiedDocumentTypes: [
        for (final item in attrs.list('ramonVerifiedDocumentTypes'))
          VerifiedDocumentType.fromJson(item),
      ],
      turnstileSiteKey: turnstile.string('site_key', attrs.string('flectar-turnstile.site_key')),
      turnstileSignup: turnstile.boolean('signup', attrs.boolean('flectar-turnstile.signup')),
      turnstileSignin: turnstile.boolean('signin', attrs.boolean('flectar-turnstile.signin')),
      turnstileForgot: turnstile.boolean('forgot', attrs.boolean('flectar-turnstile.forgot')),
      calendarEnabled:
          calendar.contains('defaultView') ||
          attrs.contains('ernestdefoe-calendar.defaultView'),
      calendarDefaultView: calendar.string(
        'defaultView',
        attrs.string('ernestdefoe-calendar.defaultView', 'month'),
      ),
      calendarWeekStartsOn: calendar.integer(
        'weekStartsOn',
        attrs.integer('ernestdefoe-calendar.weekStartsOn', 1),
      ),
      calendarShowIndexWidget: calendar.boolean(
        'showIndexWidget',
        attrs.boolean('ernestdefoe-calendar.showIndexWidget'),
      ),
      calendarIndexWidgetCount: calendar.integer(
        'indexWidgetCount',
        attrs.integer('ernestdefoe-calendar.indexWidgetCount', 3),
      ),
      calendarShowPulseWidget: calendar.boolean(
        'showPulseWidget',
        attrs.boolean('ernestdefoe-calendar.showPulseWidget'),
      ),
      calendarShowMemoriesWidget: calendar.boolean(
        'showMemoriesWidget',
        attrs.boolean('ernestdefoe-calendar.showMemoriesWidget'),
      ),
      calendarShowCelebrationsWidget: calendar.boolean(
        'showCelebrationsWidget',
        attrs.boolean('ernestdefoe-calendar.showCelebrationsWidget'),
      ),
      calendarLocationMode: calendar.string(
        'locationMode',
        attrs.string('ernestdefoe-calendar.locationMode', 'off'),
      ),
      calendarPostsAsEvents: calendar.boolean(
        'postsAs',
        attrs.boolean('ernestdefoe-calendar.postsAs'),
      ),
      calendarHideNavLink: calendar.boolean(
        'hideNavLink',
        attrs.boolean('ernestdefoe-calendar.hideNavLink'),
      ),
      canManageCalendar: attrs.boolean('canManageCalendar'),
      canCreateCalendarEvent: attrs.boolean('canCreateEvent'),
      calendarCoverUploads: attrs.boolean('calendarCoverUploads'),
      calendarDateOrder: calendar.string(
        'dateOrder',
        attrs.string('ernestdefoe-calendar.dateOrder', 'auto'),
      ),
      // fof-pages 没有可靠的「已启用」标志：`fofPagesHome` 只在站长把
      // 某个页面设为首页时才有值，未设置时键存在但为 null。因此同时
      // 参考 fof-links 中是否有指向 `/p/<slug>` 的站内链接。
      pagesEnabled:
          attrs.contains('fofPagesHome') ||
          attrs.contains('fof-pages.home') ||
          links.any((link) => link.pageSlug != null),
      pagesHome: attrs.contains('fofPagesHome')
          ? attrs.string('fofPagesHome')
          : (attrs.contains('fof-pages.home') ? attrs.string('fof-pages.home') : null),
      links: links,
      userBioMaxLength: bio.integer('maxLength', attrs.integer('fof-user-bio.maxLength')),
      userBioMaxLines: bio.integer('maxLines', attrs.integer('fof-user-bio.maxLines')),
      bestAnswerShowMaxLines: bestAnswer.integer(
        'show_max_lines',
        attrs.integer('fof-best-answer.show_max_lines'),
      ),
      showBestAnswerFilterUi: attrs.boolean('showBestAnswerFilterUi'),
      useAlternativeBestAnswerUi: attrs.boolean('useAlternativeBestAnswerUi'),
      reactionsAllowAnonymous: attrs.boolean('fofReactionsAllowAnonymous'),
      reactionsCdnUrl: attrs.string('fofReactionsCdnUrl'),
      reactions: reactions,
      emojiCdn: attrs.string('flarum-emoji.cdn'),
      digestDaily: digest.boolean('daily'),
      digestWeekly: digest.boolean('weekly'),
      digestMonthly: digest.boolean('monthly'),
      referralRequired: attrs.boolean('referralRequired'),
      referralEnabled:
          attrs.contains('referralRequired') || attrs.contains('referralEnabled'),
      nicknameDriver: attrs.string('displayNameDriver') == 'nickname',
      setNicknameOnRegistration: attrs.boolean('setNicknameOnRegistration'),
      randomizeUsernameOnRegistration: attrs.boolean(
        'randomizeUsernameOnRegistration',
      ),
      notificationHubEnabled:
          attrs.boolean('huseyinfilizNotificationAll') ||
          attrs.boolean('huseyinfilizNotificationUser'),
      twoFactorEnabled: attrs.contains('ianm-twofactor.enabled')
          ? attrs.boolean('ianm-twofactor.enabled')
          : attrs.contains('twoFactorEnabled'),
      canUpload: upload.boolean('canUpload', attrs.boolean('fof-upload.canUpload')),
      canDownload: upload.boolean('canDownload', attrs.boolean('fof-upload.canDownload')),
    );
  }

  /// 读取带点号前缀的扁平属性（如 `ernestdefoe-calendar.defaultView`），
  /// 去掉前缀后以子键形式返回，便于统一读取。
  static JsonReader _prefixed(JsonReader attrs, String prefix) {
    final result = <String, Object?>{};
    for (final entry in attrs.json.entries) {
      if (entry.key.startsWith(prefix)) {
        result[entry.key.substring(prefix.length)] = entry.value;
      }
    }
    return JsonReader(result);
  }

  /// 读取 JSON:API 关系中的单个资源 id（to-one），缺失时返回 null。
  ///
  /// 兼容 `{data: {type, id}}` 与 `{data: null}` 两种形式。
  static String? _relationshipId(
    Map<String, Object?> relationships,
    String name,
  ) {
    final relation = relationships[name];
    if (relation is! Map) return null;
    final data = relation['data'];
    if (data is! Map) return null;
    final id = data['id']?.toString().trim();
    return (id == null || id.isEmpty) ? null : id;
  }
}
