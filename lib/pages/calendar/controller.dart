/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:codegrove/data/api/extensions/forum_extensions_api.dart';
import 'package:codegrove/data/api/flarum_transport_error.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/session/session_state.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/utils/log_util.dart';

/// 日历页的视图模式。
///
/// - [month]：月网格 + 选中日的事件列表（默认）。
/// - [week]：7 天时间网格（小时刻度），顶部为全天事件条。
/// - [day]：单日时间网格。
/// - [list]：从今天开始的即将到来事件列表。
enum CalendarViewMode { month, week, day, list }

extension CalendarViewModeX on CalendarViewMode {
  /// 是否为带小时刻度的时间网格视图。
  bool get isTimeGrid =>
      this == CalendarViewMode.week || this == CalendarViewMode.day;

  /// 服务端 `defaultView` 配置值。
  String get configValue => switch (this) {
    CalendarViewMode.month => 'month',
    CalendarViewMode.week => 'week',
    CalendarViewMode.day => 'day',
    CalendarViewMode.list => 'list',
  };

  /// 解析服务端 `defaultView`；未知值回退到月视图。
  static CalendarViewMode fromConfig(String? raw) => switch (raw?.trim()) {
    'week' => CalendarViewMode.week,
    'day' => CalendarViewMode.day,
    'list' => CalendarViewMode.list,
    _ => CalendarViewMode.month,
  };
}

class CalendarController extends GetxController {
  static const String tag = 'calendar';

  final ForumExtensionsApi _api = getIt<ForumExtensionsApi>();
  final ForumRepository _forumRepo = getIt<ForumRepository>();
  final SessionState _session = getIt<SessionState>();

  // ─────────────────────────── 状态 ───────────────────────────

  final Rx<CalendarViewMode> viewMode = CalendarViewMode.month.obs;
  final RxBool isLoading = false.obs;
  final RxBool hasLoaded = false.obs;
  final Rxn<RepoError> error = Rxn<RepoError>();

  final Rx<CalendarSnapshot> snapshot = const CalendarSnapshot().obs;

  /// 当前显示的月份（取该月 1 日 00:00 本地时间）。
  final Rx<DateTime> focusedMonth = _firstDayOfMonth(DateTime.now()).obs;

  /// 当前选中的日期（按天）。
  final Rx<DateTime> selectedDay = _dayOf(DateTime.now()).obs;

  /// 当前选中的分类筛选；null 表示全部。
  final RxnInt categoryFilter = RxnInt();

  CancelToken? _cancelToken;

  /// 已加载过事件的月份范围（用于避免重复请求）。
  DateTime? _loadedFrom;
  DateTime? _loadedTo;

  // ─────────────────────────── 配置 ───────────────────────────

  ForumExtensionFlags get _flags =>
      _forumRepo.cachedForumInfo?.extensions ?? const ForumExtensionFlags();

  /// 周起始日：1 = 周一，7 = 周日（服务端 `weekStartsOn`）。
  int get weekStartsOn => _flags.calendarWeekStartsOn.clamp(1, 7);

  bool get showPulse => _flags.calendarShowPulseWidget;
  bool get showCelebrations => _flags.calendarShowCelebrationsWidget;
  bool get canCreateEvent =>
      _session.current.isAuthenticated && _flags.canCreateCalendarEvent;

  // ─────────────────────────── 派生数据 ───────────────────────────

  /// 当前筛选条件下的事件。
  List<CalendarEvent> get visibleEvents {
    final filter = categoryFilter.value;
    final events = snapshot.value.events;
    if (filter == null) return events;
    return [
      for (final e in events)
        if (e.categoryId == filter) e,
    ];
  }

  /// 选中日期的事件。
  List<CalendarEvent> get eventsOnSelectedDay =>
      _filtered(snapshot.value.eventsOn(selectedDay.value));

  /// 列表模式下：从选中日期开始的即将到来的事件。
  List<CalendarEvent> get upcomingEvents {
    final from = _dayOf(DateTime.now());
    final list = _filtered(snapshot.value.upcoming(from, limit: 100));
    return list;
  }

  List<CalendarCategory> get categories => snapshot.value.categories;

  List<CalendarCelebration> get celebrations => snapshot.value.celebrations;

  /// 「那年今日」回忆（往年同一天发布的帖子）。
  List<CalendarMemory> get memories => snapshot.value.memories;

  CalendarPulse get pulse => snapshot.value.pulse;

  /// 是否显示「那年今日」区块（服务端 `showMemoriesWidget`）。
  bool get showMemories => _flags.calendarShowMemoriesWidget;

  /// 活跃度排行榜（服务端 `pulse.leaders`，已按活跃数降序）。
  List<CalendarPulseLeader> get leaders => pulse.leaders;

  /// 日历订阅地址（`{baseUrl}/calendar/feed.ics`）。
  ///
  /// ernestdefoe-calendar 把 iCal 订阅流挂在论坛根路径下的
  /// `/calendar/feed.ics`（不是 `/api` 前缀），这里拼上论坛根地址
  /// 得到可直接导入 Google / Apple / Outlook 日历的完整 URL。
  String get subscriptionUrl {
    final base = _forumRepo.baseUrl.trim();
    if (base.isEmpty) return '';
    final normalized = base.endsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    return '$normalized/calendar/feed.ics';
  }

  // ─────────────────────── 周 / 日视图派生数据 ───────────────────────

  /// 周视图中 [selectedDay] 所在周的第一天（按 [weekStartsOn] 对齐）。
  DateTime get weekStart => startOfWeek(selectedDay.value, weekStartsOn);

  /// 周视图的 7 天（本地时区，按天）。
  List<DateTime> get weekDays => [
    for (var i = 0; i < 7; i++) weekStart.add(Duration(days: i)),
  ];

  /// 时间网格中要显示的日期：周视图 7 天，日视图 1 天。
  List<DateTime> get timeGridDays => viewMode.value == CalendarViewMode.day
      ? [selectedDay.value]
      : weekDays;

  /// 某天的事件（已应用分类筛选，按开始时间排序）。
  List<CalendarEvent> eventsOn(DateTime day) =>
      _filtered(snapshot.value.eventsOn(day));

  /// 时间网格标题用的周区间文案（如「3月2日 – 3月8日」）。
  String weekRangeLabel(String locale) {
    final days = weekDays;
    final first = days.first;
    final last = days.last;
    final sameMonth = first.month == last.month && first.year == last.year;
    final startText = sameMonth
        ? DateFormat.MMMd(locale).format(first)
        : DateFormat.yMMMd(locale).format(first);
    final endText = DateFormat.yMMMd(locale).format(last);
    return '$startText – $endText';
  }

  /// 某天是否为今天。
  static bool isToday(DateTime day) {
    final now = DateTime.now();
    return day.year == now.year && day.month == now.month && day.day == now.day;
  }

  /// 以 [weekStartsOn]（1 = 周一 … 7 = 周日）为一周起点，返回 [day] 所在周的第一天。
  static DateTime startOfWeek(DateTime day, int weekStartsOn) {
    final d = _dayOf(day);
    final shift = (d.weekday - weekStartsOn) % 7;
    return d.subtract(Duration(days: shift));
  }

  List<CalendarEvent> _filtered(List<CalendarEvent> events) {
    final filter = categoryFilter.value;
    if (filter == null) return events;
    return [
      for (final e in events)
        if (e.categoryId == filter) e,
    ];
  }

  // ─────────────────────────── 生命周期 ───────────────────────────

  @override
  void onInit() {
    super.onInit();
    // 默认视图由服务端配置决定（month / week / day / list）。
    viewMode.value = CalendarViewModeX.fromConfig(_flags.calendarDefaultView);
  }

  @override
  void onClose() {
    _cancelToken?.cancel('calendar controller closed');
    super.onClose();
  }

  // ─────────────────────────── 加载 ───────────────────────────

  /// 首次进入页面时调用。
  ///
  /// 只以 [hasLoaded] 为守卫：[isLoading] 可能在上一次请求被取消后
  /// 残留为 true（见 [load] 的 finally），若据此跳过会永远停在骨架屏。
  Future<void> ensureLoaded() async {
    if (hasLoaded.value) return;
    await load();
  }

  /// 加载当前聚焦范围的事件。
  ///
  /// 月视图取聚焦月份前后各扩展一周（覆盖跨月多日事件）；
  /// 周 / 日视图取可见日期范围前后各扩展一周，保证跨周边界时
  /// 相邻月份的事件也在缓存内。
  Future<void> load({bool force = false}) async {
    final DateTime from;
    final DateTime to;
    if (viewMode.value.isTimeGrid) {
      final days = timeGridDays;
      from = days.first.subtract(const Duration(days: 7));
      to = days.last.add(const Duration(days: 8));
    } else {
      final month = focusedMonth.value;
      from = DateTime(month.year, month.month, 1 - 7);
      to = DateTime(month.year, month.month + 1, 7);
    }

    if (!force &&
        _loadedFrom != null &&
        _loadedTo != null &&
        !from.isBefore(_loadedFrom!) &&
        !to.isAfter(_loadedTo!)) {
      // 已在缓存范围内，无需重新请求。
      hasLoaded.value = true;
      return;
    }

    _cancelToken?.cancel('superseded');
    final token = CancelToken();
    _cancelToken = token;

    isLoading.value = true;
    error.value = null;
    try {
      final result = await _api.fetchCalendarSnapshot(
        from: from,
        to: to,
        cancelToken: token,
      );
      if (token.isCancelled) return;
      snapshot.value = result;
      _loadedFrom = from;
      _loadedTo = to;
      hasLoaded.value = true;
    } on FlarumTransportError catch (e) {
      if (token.isCancelled || e.cancelled) return;
      LogUtil.error('[Calendar] load failed: ${e.message}');
      error.value = RepoError.fromTransport(e, extensionEndpoint: true);
      hasLoaded.value = true;
    } catch (e, s) {
      if (token.isCancelled) return;
      LogUtil.error('[Calendar] load failed: $e');
      error.value = RepoError.unknown(e, s);
      hasLoaded.value = true;
    } finally {
      // 被取消（superseded / onClose）时也要复位：只要没有更新的 load()
      // 接管（_cancelToken 仍是本次 token），就不能让 isLoading 残留为 true，
      // 否则后续 ensureLoaded() 会永久跳过、页面卡在骨架屏。
      if (identical(_cancelToken, token) || !token.isCancelled) {
        isLoading.value = false;
      }
    }
  }

  @override
  Future<void> refresh() async {
    await load(force: true);
  }

  // ─────────────────────────── 写操作 ───────────────────────────

  /// 创建日历事件。
  ///
  /// 成功后把聚焦月份切到事件起始日所在月并强制刷新，让新事件立刻可见；
  /// 失败时返回 [RepoError]（422 校验错误会带 `validationErrors`，
  /// 键为字段名，可直接显示在对应输入框下方）。
  Future<RepoResult<CalendarEvent>> createEvent({
    required String title,
    required DateTime start,
    DateTime? end,
    bool allDay = false,
    String location = '',
    String url = '',
    String description = '',
    int? categoryId,
  }) async {
    final result = await RepoResult.guard(
      () => _api.createCalendarEvent(
        title: title,
        start: start,
        end: end,
        allDay: allDay,
        location: location,
        url: url,
        description: description,
        categoryId: categoryId,
      ),
      name: 'calendar.createEvent',
    );
    if (result.isSuccess) {
      final created = result.data!;
      // 新事件可能落在当前加载范围之外，先跳到它的月份再强制刷新。
      selectDay(created.localStart);
      await load(force: true);
    } else {
      LogUtil.warn('[Calendar] create event failed: ${result.error?.message}');
    }
    return result;
  }

  /// 修改事件（`PATCH /api/calendar/events/{id}`）。
  ///
  /// 成功后用服务端返回的事件替换快照中的对应实例；失败时返回 [RepoError]
  /// （422 校验错误会带 `validationErrors`）。
  Future<RepoResult<CalendarEvent>> updateEvent(
    CalendarEvent event, {
    String? title,
    DateTime? start,
    DateTime? end,
    bool? allDay,
    String? location,
    String? url,
    String? description,
    int? categoryId,
  }) async {
    final result = await RepoResult.guard(
      () => _api.updateCalendarEvent(
        event.id,
        title: title,
        start: start,
        end: end,
        allDay: allDay,
        location: location,
        url: url,
        description: description,
        categoryId: categoryId,
      ),
      name: 'calendar.updateEvent',
    );
    if (result.isSuccess) {
      applyUpdatedEvent(result.data!, fallbackKey: event.occurrenceKey);
    } else {
      LogUtil.warn('[Calendar] update event failed: ${result.error?.message}');
    }
    return result;
  }

  /// 把服务端返回的更新后事件写回快照（详情页编辑成功后也会调用）。
  ///
  /// 时间可能被改到当前加载范围之外，此时直接移除旧实例即可。
  Future<void> applyUpdatedEvent(
    CalendarEvent updated, {
    String? fallbackKey,
  }) async {
    final key = fallbackKey ?? updated.occurrenceKey;
    final current = snapshot.value;
    if (current.eventByKey(key) == null) return;
    snapshot.value = current.replaceEvent(key, updated);
  }

  /// 删除事件（`DELETE /api/calendar/events/{id}`）。
  ///
  /// 成功返回 null 并从快照中移除；失败返回可直接展示的 [RepoError]。
  Future<RepoError?> deleteEvent(CalendarEvent event) async {
    final result = await RepoResult.guard(
      () => _api.deleteCalendarEvent(event.id),
      name: 'calendar.deleteEvent',
    );
    if (!result.isSuccess) {
      LogUtil.warn('[Calendar] delete event failed: ${result.error?.message}');
      return result.error;
    }
    snapshot.value = snapshot.value.removeEvent(event.occurrenceKey);
    return null;
  }

  /// 提交 RSVP（[status] 为 null 表示取消表态）。
  ///
  /// 先乐观更新本地快照，让按钮立刻响应；服务端返回后用真实计数校正，
  /// 失败则回滚。返回 `null` 表示成功，否则为可直接展示的错误。
  Future<RepoError?> rsvp(CalendarEvent event, CalendarRsvpStatus? status) async {
    if (!_session.current.isAuthenticated) {
      return const RepoError(
        type: RepoErrorType.forbidden,
        message: 'Login required to RSVP.',
        statusCode: 401,
      );
    }
    final previous = snapshot.value;
    snapshot.value = previous.replaceEvent(
      event.occurrenceKey,
      event.copyWithRsvp(_optimisticRsvp(event, status)),
    );

    final result = await RepoResult.guard(
      () => _api.rsvpCalendarEvent(event.id, status: status),
      name: 'calendar.rsvp',
    );
    if (result.isSuccess) {
      snapshot.value = snapshot.value.replaceEvent(
        event.occurrenceKey,
        event.copyWithRsvp(result.data!),
      );
      return null;
    }
    // 回滚到操作前的状态。
    snapshot.value = snapshot.value.replaceEvent(event.occurrenceKey, event);
    LogUtil.warn('[Calendar] rsvp failed: ${result.error?.message}');
    return result.error;
  }

  /// 乐观估算 RSVP 后的计数与参与人列表。
  static CalendarRsvpResult _optimisticRsvp(
    CalendarEvent event,
    CalendarRsvpStatus? next,
  ) {
    var going = event.goingCount;
    var interested = event.interestedCount;
    final prev = event.myRsvp;
    if (prev == CalendarRsvpStatus.going) going--;
    if (prev == CalendarRsvpStatus.interested) interested--;
    if (next == CalendarRsvpStatus.going) going++;
    if (next == CalendarRsvpStatus.interested) interested++;
    return CalendarRsvpResult(
      going: going < 0 ? 0 : going,
      interested: interested < 0 ? 0 : interested,
      mine: next,
      // 参与人的完整列表由服务端返回后校正，这里先沿用旧值。
      attendees: event.attendees,
    );
  }

  /// 当前登录用户 id（未登录为 null）。
  int? get currentUserId => _session.current.userId;

  bool get isAuthenticated => _session.current.isAuthenticated;

  // ─────────────────────────── 导航 ───────────────────────────

  void selectViewMode(CalendarViewMode mode) {
    if (viewMode.value == mode) return;
    viewMode.value = mode;
    // 月 / 周 / 日视图的加载范围不同（月视图取整月 ±7 天，时间网格取
    // 可见周 ±7 天），切换后缓存范围可能不再覆盖，交给 load() 的
    // 缓存短路判断是否需要重新请求。
    unawaited(load());
  }

  void selectDay(DateTime day) {
    final d = _dayOf(day);
    selectedDay.value = d;
    // 选中日期不在当前月时切换月份。
    if (d.year != focusedMonth.value.year ||
        d.month != focusedMonth.value.month) {
      focusedMonth.value = _firstDayOfMonth(d);
      unawaited(load());
    }
  }

  void goToPreviousMonth() => _shiftMonth(-1);

  void goToNextMonth() => _shiftMonth(1);

  /// 周 / 日视图：向前（[delta] < 0）或向后（[delta] > 0）翻一页。
  ///
  /// 周视图一次移动 7 天，日视图一次移动 1 天；同时把聚焦月份
  /// 同步到目标日期所在月，以便 [load] 拉取正确范围的事件。
  void shiftPeriod(int delta) {
    final step = viewMode.value == CalendarViewMode.day ? 1 : 7;
    final target = _dayOf(selectedDay.value).add(Duration(days: step * delta));
    _jumpTo(target);
  }

  void goToPreviousPeriod() => shiftPeriod(-1);

  void goToNextPeriod() => shiftPeriod(1);

  /// 跳到今天：选中今天，并同步聚焦月份。
  void goToToday() {
    _jumpTo(_dayOf(DateTime.now()));
  }

  void _jumpTo(DateTime day) {
    final d = _dayOf(day);
    selectedDay.value = d;
    final month = _firstDayOfMonth(d);
    final changed = month != focusedMonth.value;
    focusedMonth.value = month;
    if (changed) unawaited(load());
  }

  void _shiftMonth(int delta) {
    final m = focusedMonth.value;
    focusedMonth.value = DateTime(m.year, m.month + delta, 1);
    unawaited(load());
  }

  void setCategoryFilter(int? categoryId) {
    if (categoryFilter.value == categoryId) return;
    categoryFilter.value = categoryId;
  }

  // ─────────────────────────── 工具 ───────────────────────────

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime _firstDayOfMonth(DateTime d) => DateTime(d.year, d.month, 1);
}
