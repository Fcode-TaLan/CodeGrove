/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:codegrove/data/api/flarum_api_client.dart';
import 'package:codegrove/data/api/flarum_query.dart';
import 'package:codegrove/data/json/json_reader.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:dio/dio.dart' show CancelToken;

import '../services/api_parsing.dart';

/// 各 Flarum 扩展的 API 客户端。
///
/// 覆盖的扩展与端点：
/// - ernestdefoe-calendar：`/api/calendar/events|categories|pulse|celebrations|
///   onthisday|activity/{userId}`（读取）与 `POST /api/calendar/events`、
///   `PATCH|DELETE /api/calendar/events/{id}`、`POST .../rsvp`（写操作）
/// - fof-pages：`/api/pages`
/// - fof-reactions：`/api/posts/{id}` 的 `reaction` 属性写操作
///
/// 这些端点返回的多是扁平 JSON（非 JSON:API），因此直接用 [JsonReader] 解析；
/// 对 `data` 包裹层做了兼容（部分端点返回 `{data: [...]}`，部分直接返回数组）。
class ForumExtensionsApi {
  ForumExtensionsApi(this.client);

  final FlarumApiClient client;

  static const String _calendar = '/api/calendar';

  // ─────────────────────────── 日历 ───────────────────────────

  /// 读取指定时间范围内的日历事件。
  ///
  /// 服务端（`ListEventsController`）的查询参数是 `from` / `to`（`yyyy-MM-dd`）
  /// 与 `category`（slug 或 id）；不传时默认取「当月 1 日起 2 个月」，
  /// 窗口上限 420 天、最多 400 个事件 / 3000 个循环实例。
  /// 响应形如 `{data: [...], categories: [...]}`，分类一并解析进
  /// [CalendarEventsResult]。
  Future<CalendarEventsResult> fetchCalendarEvents({
    DateTime? from,
    DateTime? to,
    int? categoryId,
    CancelToken? cancelToken,
  }) async {
    final query = <String, dynamic>{};
    if (from != null) query['from'] = _formatDate(from);
    if (to != null) query['to'] = _formatDate(to);
    if (categoryId != null && categoryId > 0) {
      query['category'] = categoryId.toString();
    }
    final response = await client.get<Object?>(
      '$_calendar/events',
      query: query.isEmpty ? null : query,
      cancelToken: cancelToken,
    );
    return CalendarEventsResult(
      events: parseCalendarEvents(response.data),
      categories: parseCalendarCategories(_categoriesOf(response.data)),
    );
  }

  /// 读取单个事件（`GET /api/calendar/events/{id}`）。
  Future<CalendarEvent?> fetchCalendarEvent(
    int id, {
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      '$_calendar/events/$id',
      cancelToken: cancelToken,
    );
    return _eventOf(response.data);
  }

  Future<List<CalendarCategory>> fetchCalendarCategories({
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      '$_calendar/categories',
      cancelToken: cancelToken,
    );
    return parseCalendarCategories(response.data);
  }

  Future<CalendarPulse> fetchCalendarPulse({CancelToken? cancelToken}) async {
    final response = await client.get<Object?>(
      '$_calendar/pulse',
      cancelToken: cancelToken,
    );
    return CalendarPulse.fromJson(response.data);
  }

  Future<List<CalendarCelebration>> fetchCalendarCelebrations({
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      '$_calendar/celebrations',
      cancelToken: cancelToken,
    );
    return parseCalendarCelebrations(response.data);
  }

  /// 一次性读取日历页所需的全部数据。
  ///
  /// 事件响应已自带 `categories`，因此不再单独请求分类接口；
  /// 活跃度、回忆与纪念日失败则静默降级为空（它们是辅助信息）。
  Future<CalendarSnapshot> fetchCalendarSnapshot({
    DateTime? from,
    DateTime? to,
    CancelToken? cancelToken,
  }) async {
    final results = await Future.wait<Object?>([
      fetchCalendarEvents(from: from, to: to, cancelToken: cancelToken),
      _optional(() => fetchCalendarPulse(cancelToken: cancelToken)),
      _optional(() => fetchCalendarOnThisDay(cancelToken: cancelToken)),
      _optional(() => fetchCalendarCelebrations(cancelToken: cancelToken)),
    ]);
    final eventsResult = results[0] as CalendarEventsResult;
    return CalendarSnapshot(
      events: eventsResult.events,
      categories: eventsResult.categories,
      pulse: (results[1] as CalendarPulse?) ?? const CalendarPulse(),
      memories: (results[2] as List<CalendarMemory>?) ?? const [],
      celebrations: (results[3] as List<CalendarCelebration>?) ?? const [],
      eventsLoaded: true,
    );
  }

  /// 创建日历事件（ernestdefoe-calendar）：`POST /api/calendar/events`。
  ///
  /// 请求体为 JSON:API 信封 `{data: {attributes: {...}}}`，服务端只强制要求
  /// `title` 与 `start`；`start` / `end` 需为带时区偏移的 ISO-8601 字符串
  /// （全天事件传当日 UTC 零点）。成功时返回 `{"data": {...}}`（扁平事件对象），
  /// 这里解析为 [CalendarEvent]；校验失败为 422，由调用方映射为
  /// [RepoErrorType.validation] 并读取 `validationErrors`。
  Future<CalendarEvent?> createCalendarEvent({
    required String title,
    required DateTime start,
    DateTime? end,
    bool allDay = false,
    String location = '',
    String url = '',
    String description = '',
    int? categoryId,
    CancelToken? cancelToken,
  }) async {
    final attributes = <String, dynamic>{
      'title': title.trim(),
      'start': start.toUtc().toIso8601String(),
      'allDay': allDay,
    };
    if (end != null) attributes['end'] = end.toUtc().toIso8601String();
    final trimmedLocation = location.trim();
    if (trimmedLocation.isNotEmpty) attributes['location'] = trimmedLocation;
    final trimmedUrl = url.trim();
    if (trimmedUrl.isNotEmpty) attributes['url'] = trimmedUrl;
    final trimmedDescription = description.trim();
    if (trimmedDescription.isNotEmpty) {
      attributes['description'] = trimmedDescription;
    }
    if (categoryId != null && categoryId > 0) {
      attributes['categoryId'] = categoryId;
    }

    final response = await client.post<Object?>(
      '$_calendar/events',
      data: {
        'data': {'attributes': attributes},
      },
      cancelToken: cancelToken,
    );
    final code = response.statusCode ?? 0;
    if (code != 200 && code != 201) return null;
    final body = response.data;
    if (body is Map) {
      final data = asJsonMap(body)['data'];
      if (data is Map) return CalendarEvent.fromJson(data);
      // 兼容直接返回事件对象的实现。
      if (asJsonMap(body).containsKey('title')) {
        return CalendarEvent.fromJson(body);
      }
    }
    return null;
  }

  /// 修改事件（`PATCH /api/calendar/events/{id}`），请求体与创建相同。
  ///
  /// 仅需传入要修改的字段；成功时返回更新后的事件对象。
  Future<CalendarEvent?> updateCalendarEvent(
    int id, {
    String? title,
    DateTime? start,
    DateTime? end,
    bool? allDay,
    String? location,
    String? url,
    String? description,
    int? categoryId,
    CancelToken? cancelToken,
  }) async {
    final attributes = <String, dynamic>{};
    if (title != null) attributes['title'] = title.trim();
    if (start != null) attributes['start'] = start.toUtc().toIso8601String();
    if (end != null) attributes['end'] = end.toUtc().toIso8601String();
    if (allDay != null) attributes['allDay'] = allDay;
    if (location != null) attributes['location'] = location.trim();
    if (url != null) attributes['url'] = url.trim();
    if (description != null) attributes['description'] = description.trim();
    if (categoryId != null) attributes['categoryId'] = categoryId;

    final response = await client.patch<Object?>(
      '$_calendar/events/$id',
      data: {
        'data': {'attributes': attributes},
      },
      cancelToken: cancelToken,
    );
    return _eventOf(response.data);
  }

  /// 删除事件（`DELETE /api/calendar/events/{id}`，成功返回 204）。
  Future<void> deleteCalendarEvent(int id, {CancelToken? cancelToken}) async {
    await client.delete<Object?>(
      '$_calendar/events/$id',
      cancelToken: cancelToken,
    );
  }

  /// 提交 RSVP（`POST /api/calendar/events/{id}/rsvp`）。
  ///
  /// [status] 为 null 表示取消表态（协议值 `none`）。服务端返回最新的
  /// `{going, interested, mine, attendees}`；需登录，且分类 `rsvp=false`
  /// 时会被拒绝（403）。
  Future<CalendarRsvpResult> rsvpCalendarEvent(
    int id, {
    CalendarRsvpStatus? status,
    CancelToken? cancelToken,
  }) async {
    final response = await client.post<Object?>(
      '$_calendar/events/$id/rsvp',
      data: {
        'data': {'status': status?.value ?? 'none'},
      },
      cancelToken: cancelToken,
    );
    return CalendarRsvpResult.fromJson(response.data);
  }

  /// 「那年今日」（`GET /api/calendar/onthisday?limit=N`，1–20，默认 6）。
  Future<List<CalendarMemory>> fetchCalendarOnThisDay({
    int limit = 6,
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      '$_calendar/onthisday',
      query: {'limit': limit.clamp(1, 20).toString()},
      cancelToken: cancelToken,
    );
    return parseCalendarMemories(response.data);
  }

  /// 某位用户的活跃度热力图（`GET /api/calendar/activity/{userId}`）。
  Future<CalendarUserActivity> fetchCalendarUserActivity(
    int userId, {
    CancelToken? cancelToken,
  }) async {
    final response = await client.get<Object?>(
      '$_calendar/activity/$userId',
      cancelToken: cancelToken,
    );
    return CalendarUserActivity.fromJson(response.data);
  }

  /// 辅助数据请求失败时返回 null，不影响页面主体。
  static Future<Object?> _optional(Future<Object?> Function() task) async {
    try {
      return await task();
    } catch (_) {
      return null;
    }
  }

  // ─────────────────────────── 自定义页面 ───────────────────────────

  Future<List<ForumPage>> fetchPages({CancelToken? cancelToken}) async {
    final response = await client.get<Object?>(
      '/api/pages',
      query: FlarumQuery().sort('title').build(),
      cancelToken: cancelToken,
    );
    return parsePages(response.data);
  }

  Future<ForumPage?> fetchPage(int id, {CancelToken? cancelToken}) async {
    final response = await client.get<Object?>(
      '/api/pages/$id',
      cancelToken: cancelToken,
    );
    final document = documentOf(response.data);
    final resource = document.data;
    if (resource is! Map) return null;
    final map = asJsonMap(resource);
    if (map['type'] != 'pages') return null;
    final pageId = int.tryParse(map['id']?.toString() ?? '') ?? id;
    return ForumPage.fromResource(
      JsonReader(asJsonMap(map['attributes'])),
      pageId,
    );
  }

  /// 按 slug 查找页面（fof-pages 支持 `filter[slug]`）。
  ///
  /// fof-links 的导航链接只给出 `/p/<slug>` 形式的地址，没有页面 id，
  /// 因此从链接进入阅读页时需要先按 slug 解析出页面。找不到时返回 null。
  Future<ForumPage?> fetchPageBySlug(
    String slug, {
    CancelToken? cancelToken,
  }) async {
    final query = FlarumQuery().filter('slug', slug).build();
    final response = await client.get<Object?>(
      '/api/pages',
      query: query,
      cancelToken: cancelToken,
    );
    for (final page in parsePages(response.data)) {
      if (page.slug == slug) return page;
    }
    return null;
  }

  // ─────────────────────────── 反应 ───────────────────────────

  /// 给帖子添加 / 切换 / 取消反应。
  ///
  /// [reactionId] 为 null 表示取消当前反应。服务端返回更新后的帖子资源，
  /// 调用方可用 [parsePostReaction] 读取最新的 `reactionCounts` / `userReaction`。
  Future<PostReactionState?> react(
    String postId, {
    String? reactionId,
    CancelToken? cancelToken,
  }) async {
    final response = await client.patch<Object?>(
      '/api/posts/$postId',
      data: {
        'data': {
          'type': 'posts',
          'id': postId,
          'attributes': {'reaction': reactionId},
        },
      },
      cancelToken: cancelToken,
    );
    return parsePostReaction(response.data);
  }

  // ─────────────────────────── 解析 ───────────────────────────

  static List<CalendarEvent> parseCalendarEvents(Object? raw) {
    return [
      for (final item in _unwrapList(raw)) CalendarEvent.fromJson(item),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  static List<CalendarCategory> parseCalendarCategories(Object? raw) {
    return [
      for (final item in _unwrapList(raw)) CalendarCategory.fromJson(item),
    ];
  }

  static List<CalendarMemory> parseCalendarMemories(Object? raw) {
    return [
      for (final item in _unwrapList(raw)) CalendarMemory.fromJson(item),
    ];
  }

  /// 从事件列表响应顶层的 `categories` 数组读取分类。
  static Object? _categoriesOf(Object? raw) {
    if (raw is Map) return asJsonMap(raw)['categories'];
    return null;
  }

  /// 从 `{data: {...}}` 或裸事件对象中解析单个事件。
  static CalendarEvent? _eventOf(Object? raw) {
    if (raw is! Map) return null;
    final map = asJsonMap(raw);
    final data = map['data'];
    if (data is Map) return CalendarEvent.fromJson(data);
    if (map.containsKey('title') || map.containsKey('start')) {
      return CalendarEvent.fromJson(map);
    }
    return null;
  }

  static List<CalendarCelebration> parseCalendarCelebrations(Object? raw) {
    return [
      for (final item in _unwrapList(raw)) CalendarCelebration.fromJson(item),
    ];
  }

  static List<ForumPage> parsePages(Object? raw) {
    final document = documentOf(raw);
    final pages = <ForumPage>[];
    // JSON:API 形式（`data: [{type: 'pages', id, attributes}]`）。
    for (final item in _unwrapList(raw)) {
      final map = asJsonMap(item);
      if (map['type'] == 'pages') {
        final id = int.tryParse(map['id']?.toString() ?? '') ?? 0;
        pages.add(
          ForumPage.fromResource(JsonReader(asJsonMap(map['attributes'])), id),
        );
      } else if (map.containsKey('title') || map.containsKey('slug')) {
        // 扁平 JSON 形式。
        pages.add(ForumPage.fromResource(JsonReader(map), JsonValue.asInt(map['id'])));
      }
    }
    // 部分版本把单页放在 `data` 对象里。
    if (pages.isEmpty && document.data is Map) {
      final map = asJsonMap(document.data);
      if (map['type'] == 'pages') {
        final id = int.tryParse(map['id']?.toString() ?? '') ?? 0;
        pages.add(
          ForumPage.fromResource(JsonReader(asJsonMap(map['attributes'])), id),
        );
      }
    }
    return pages;
  }

  /// 从帖子资源响应中读取反应状态。
  static PostReactionState? parsePostReaction(Object? raw) {
    final document = documentOf(raw);
    final data = document.data;
    if (data is! Map) return null;
    final map = asJsonMap(data);
    if (map['type'] != 'posts') return null;
    final attrs = JsonReader(asJsonMap(map['attributes']));
    return PostReactionState.fromAttributes(attrs);
  }

  /// 兼容 `{data: [...]}`、`{data: {items: [...]}}` 与裸数组三种返回形式。
  static List<Object?> _unwrapList(Object? raw) {
    if (raw is List) return asJsonList(raw);
    if (raw is Map) {
      final map = asJsonMap(raw);
      final data = map['data'];
      if (data is List) return asJsonList(data);
      if (data is Map) {
        final inner = asJsonMap(data);
        for (final key in const ['items', 'events', 'categories', 'pages']) {
          if (inner[key] is List) return asJsonList(inner[key]);
        }
      }
      for (final key in const ['events', 'categories', 'pages', 'items']) {
        if (map[key] is List) return asJsonList(map[key]);
      }
    }
    return const [];
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}

/// 帖子的反应状态（fof-reactions）。
///
/// [counts] 以 reaction id 为键；[userReaction] 是当前用户已选的 reaction id。
@immutable
class PostReactionState {
  const PostReactionState({
    this.counts = const {},
    this.userReaction,
    this.canReact = false,
    this.canSeeReactions = false,
  });

  final Map<String, int> counts;
  final String? userReaction;
  final bool canReact;
  final bool canSeeReactions;

  int get total => counts.values.fold(0, (sum, value) => sum + value);

  factory PostReactionState.fromAttributes(JsonReader attrs) {
    final counts = <String, int>{};
    final raw = attrs['reactionCounts'];
    if (raw is Map) {
      raw.forEach((key, value) {
        counts[key.toString()] = JsonValue.asInt(value);
      });
    }
    final userReaction = attrs['userReaction'];
    return PostReactionState(
      counts: counts,
      userReaction: userReaction == null || userReaction.toString().isEmpty
          ? null
          : userReaction.toString(),
      canReact: attrs.boolean('canReact'),
      canSeeReactions: attrs.boolean('canSeeReactions'),
    );
  }
}
