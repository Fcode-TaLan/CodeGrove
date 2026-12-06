/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/calendar/controller.dart';
import 'package:codegrove/pages/calendar/widgets/calendar_colors.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:intl/intl.dart';

/// 日历事件新建 / 编辑页（ernestdefoe-calendar）。
///
/// 新建对应 `POST /api/calendar/events`，编辑对应 `PATCH /api/calendar/events/{id}`
/// （传入 [editing] 即进入编辑模式，表单预填该事件的字段）。
/// 服务端只强制要求 `title` 与 `start`，其余字段（结束时间、全天、分类、
/// 地点、链接、描述）均为可选。提交失败时按服务端 422 的 `validationErrors`
/// （键为字段名）在对应输入框下方显示错误；成功后由 [CalendarController]
/// 同步列表。编辑模式下页面以更新后的 [CalendarEvent] 作为路由返回值。
class CalendarEventCreatePage extends StatefulWidget {
  const CalendarEventCreatePage({
    super.key,
    required this.controller,
    this.initialDay,
    this.editing,
    this.categories = const [],
  });

  final CalendarController controller;

  /// 预填的起始日期（通常是当前选中的日期）。
  final DateTime? initialDay;

  /// 非空时进入编辑模式。
  final CalendarEvent? editing;

  /// 编辑模式下用于解析分类 id 的分类列表（控制器快照为空时的兜底）。
  final List<CalendarCategory> categories;

  bool get isEditing => editing != null;

  @override
  State<CalendarEventCreatePage> createState() =>
      _CalendarEventCreatePageState();
}

class _CalendarEventCreatePageState extends State<CalendarEventCreatePage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _urlController = TextEditingController();
  final _descriptionController = TextEditingController();

  late DateTime _startDate;
  late TimeOfDay _startTime;
  late DateTime _endDate;
  late TimeOfDay _endTime;
  bool _allDay = false;
  int? _categoryId;
  bool _submitting = false;

  /// 服务端返回的字段级错误（键为服务端字段名）。
  Map<String, String> _serverErrors = const {};

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing != null) {
      _prefillFrom(editing);
      return;
    }
    final day = widget.initialDay ?? widget.controller.selectedDay.value;
    _startDate = DateTime(day.year, day.month, day.day);
    _startTime = const TimeOfDay(hour: 9, minute: 0);
    _endDate = _startDate;
    _endTime = const TimeOfDay(hour: 10, minute: 0);
  }

  /// 用已有事件填充表单（编辑模式）。
  void _prefillFrom(CalendarEvent event) {
    final start = event.start.toLocal();
    // 全天事件的 end 通常是「次日 00:00」，显示时减一天。
    final rawEnd = event.end.toLocal();
    final end = event.allDay && rawEnd.isAfter(start)
        ? rawEnd.subtract(const Duration(days: 1))
        : rawEnd;
    final safeEnd = end.isBefore(start) ? start : end;
    _startDate = DateTime(start.year, start.month, start.day);
    _startTime = TimeOfDay(hour: start.hour, minute: start.minute);
    _endDate = DateTime(safeEnd.year, safeEnd.month, safeEnd.day);
    _endTime = TimeOfDay(hour: safeEnd.hour, minute: safeEnd.minute);
    _allDay = event.allDay;
    _categoryId = event.categoryId;
    _titleController.text = event.title;
    _locationController.text = event.location;
    _urlController.text = event.url;
    _descriptionController.text = event.description;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _urlController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // ─────────────────────────── 派生值 ───────────────────────────

  DateTime get _startDateTime => _allDay
      ? DateTime(_startDate.year, _startDate.month, _startDate.day)
      : DateTime(
          _startDate.year,
          _startDate.month,
          _startDate.day,
          _startTime.hour,
          _startTime.minute,
        );

  DateTime get _endDateTime => _allDay
      ? DateTime(_endDate.year, _endDate.month, _endDate.day)
      : DateTime(
          _endDate.year,
          _endDate.month,
          _endDate.day,
          _endTime.hour,
          _endTime.minute,
        );

  bool get _rangeValid => !_endDateTime.isBefore(_startDateTime);

  String? _serverError(String field) {
    final message = _serverErrors[field]?.trim();
    return (message == null || message.isEmpty) ? null : message;
  }

  // ─────────────────────────── 选择器 ───────────────────────────

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        // 起始日推后时，结束日跟着推后，避免出现结束早于开始。
        if (_endDate.isBefore(_startDate)) _endDate = _startDate;
      } else {
        _endDate = picked;
      }
      _serverErrors = _withoutKeys(_serverErrors, const {'start', 'end'});
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _startTime : _endTime;
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
      _serverErrors = _withoutKeys(_serverErrors, const {'start', 'end'});
    });
  }

  static Map<String, String> _withoutKeys(
    Map<String, String> source,
    Set<String> keys,
  ) {
    if (source.isEmpty) return source;
    return {
      for (final entry in source.entries)
        if (!keys.contains(entry.key)) entry.key: entry.value,
    };
  }

  // ─────────────────────────── 提交 ───────────────────────────

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    FocusScope.of(context).unfocus();

    final formOk = _formKey.currentState?.validate() ?? false;
    if (!formOk) return;
    if (!_rangeValid) {
      setState(() {
        _serverErrors = {
          ..._serverErrors,
          'end': l10n.calendarCreateEndBeforeStart,
        };
      });
      return;
    }

    setState(() {
      _submitting = true;
      _serverErrors = const {};
    });

    final editing = widget.editing;
    final RepoResult<CalendarEvent> result;
    if (editing != null) {
      result = await widget.controller.updateEvent(
        editing,
        title: _titleController.text,
        start: _startDateTime,
        // 全天事件不传 end，由服务端按「当日」处理，避免时区换算把事件推到次日。
        end: _allDay ? null : _endDateTime,
        allDay: _allDay,
        location: _locationController.text,
        url: _urlController.text,
        description: _descriptionController.text,
        categoryId: _categoryId,
      );
    } else {
      result = await widget.controller.createEvent(
        title: _titleController.text,
        start: _startDateTime,
        end: _allDay ? null : _endDateTime,
        allDay: _allDay,
        location: _locationController.text,
        url: _urlController.text,
        description: _descriptionController.text,
        categoryId: _categoryId,
      );
    }
    if (!mounted) return;

    if (result.isSuccess) {
      SnackbarUtils.showSuccess(
        msg: editing != null
            ? l10n.calendarEditSuccess
            : l10n.calendarCreateSuccess,
      );
      if (editing != null) {
        // 编辑模式：把更新后的事件作为路由返回值交给详情页。
        Navigator.of(context).pop(result.data);
        return;
      }
      FuiNavigation.closeCurrent(context, force: true);
      return;
    }

    final error = result.error;
    LogUtil.warn(
      '[Calendar] ${editing != null ? 'update' : 'create'} event failed: '
      '${error?.message}',
    );
    setState(() {
      _submitting = false;
      _serverErrors = error?.validationErrors ?? const {};
    });
    SnackbarUtils.showError(msg: _failureMessage(l10n, error));
  }

  static String _failureMessage(AppLocalizations l10n, RepoError? error) {
    if (error == null) return l10n.calendarCreateFailed;
    return switch (error.type) {
      RepoErrorType.validation =>
        error.validationErrors.isNotEmpty
            ? l10n.calendarCreateValidationFailed
            : (error.detail?.trim().isNotEmpty ?? false)
            ? error.detail!.trim()
            : l10n.calendarCreateValidationFailed,
      RepoErrorType.forbidden => l10n.calendarCreateForbidden,
      RepoErrorType.network || RepoErrorType.timeout =>
        l10n.pointsNetworkErrorTips,
      _ => l10n.calendarCreateFailed,
    };
  }

  // ─────────────────────────── 构建 ───────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final categories = widget.controller.snapshot.value.categories;

    return Scaffold(
      backgroundColor: context.colors.background,
      body: Column(
        children: [
          Padding(
            padding: ForumLayout.pageHeadPadding,
            child: ForumPageHead(
              title: widget.isEditing
                  ? l10n.calendarEditEvent
                  : l10n.calendarNewEvent,
              subtitle: widget.isEditing
                  ? l10n.calendarEditSubtitle
                  : l10n.calendarCreateSubtitle,
            ),
          ),
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  FUITokens.pagePadding,
                  FUITokens.gap8,
                  FUITokens.pagePadding,
                  FUITokens.gap32,
                ),
                children: [
                  _FormCard(
                    children: [
                      _LabeledField(
                        label: l10n.calendarCreateTitleLabel,
                        required: true,
                        errorText: _serverError('title'),
                        child: TextFormField(
                          controller: _titleController,
                          enabled: !_submitting,
                          maxLength: 255,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            context,
                            hintText: l10n.calendarCreateTitleHint,
                            errorText: _serverError('title'),
                          ).copyWith(counterText: ''),
                          validator: (value) =>
                              (value == null || value.trim().isEmpty)
                              ? l10n.calendarCreateTitleRequired
                              : null,
                          onChanged: (_) => _clearServerError('title'),
                        ),
                      ),
                      _AllDayTile(
                        value: _allDay,
                        enabled: !_submitting,
                        onChanged: (value) => setState(() {
                          _allDay = value;
                          _serverErrors = _withoutKeys(
                            _serverErrors,
                            const {'start', 'end', 'allDay'},
                          );
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: FUITokens.gap12),
                  _FormCard(
                    title: l10n.calendarEventTimeLabel,
                    icon: FluentIcons.clock_24_regular,
                    children: [
                      _DateTimeRow(
                        label: l10n.calendarCreateStartLabel,
                        dateText: DateFormat.yMMMEd(locale).format(_startDate),
                        timeText: _allDay
                            ? null
                            : _startTime.format(context),
                        enabled: !_submitting,
                        errorText:
                            _serverError('start') ??
                            _serverError('startDate') ??
                            _serverError('start_date'),
                        onPickDate: () => _pickDate(isStart: true),
                        onPickTime: () => _pickTime(isStart: true),
                      ),
                      _DateTimeRow(
                        label: l10n.calendarCreateEndLabel,
                        dateText: DateFormat.yMMMEd(locale).format(_endDate),
                        timeText: _allDay ? null : _endTime.format(context),
                        enabled: !_submitting,
                        errorText:
                            _serverError('end') ??
                            _serverError('endDate') ??
                            _serverError('end_date'),
                        onPickDate: () => _pickDate(isStart: false),
                        onPickTime: () => _pickTime(isStart: false),
                      ),
                    ],
                  ),
                  const SizedBox(height: FUITokens.gap12),
                  _FormCard(
                    title: l10n.calendarCreateDetailsSection,
                    icon: FluentIcons.text_description_24_regular,
                    children: [
                      if (categories.isNotEmpty) ...[
                        _LabeledField(
                          label: l10n.calendarEventCategoryLabel,
                          errorText: _serverError('categoryId'),
                          child: _CategoryPicker(
                            categories: categories,
                            selectedId: _categoryId,
                            enabled: !_submitting,
                            onChanged: (id) => setState(() {
                              _categoryId = id;
                              _serverErrors = _withoutKeys(
                                _serverErrors,
                                const {'categoryId', 'category'},
                              );
                            }),
                          ),
                        ),
                        const SizedBox(height: FUITokens.gap14),
                      ],
                      _LabeledField(
                        label: l10n.calendarEventLocationLabel,
                        errorText: _serverError('location'),
                        child: TextFormField(
                          controller: _locationController,
                          enabled: !_submitting,
                          maxLength: 255,
                          textInputAction: TextInputAction.next,
                          decoration: _inputDecoration(
                            context,
                            hintText: l10n.calendarCreateLocationHint,
                            errorText: _serverError('location'),
                            prefixIcon: FUIIcons.location,
                          ).copyWith(counterText: ''),
                          onChanged: (_) => _clearServerError('location'),
                        ),
                      ),
                      const SizedBox(height: FUITokens.gap14),
                      _LabeledField(
                        label: l10n.calendarCreateLinkLabel,
                        errorText: _serverError('url'),
                        child: TextFormField(
                          controller: _urlController,
                          enabled: !_submitting,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: _inputDecoration(
                            context,
                            hintText: 'https://',
                            errorText: _serverError('url'),
                            prefixIcon: FUIIcons.open,
                          ),
                          validator: (value) {
                            final text = value?.trim() ?? '';
                            if (text.isEmpty) return null;
                            final uri = Uri.tryParse(text);
                            final ok =
                                uri != null &&
                                uri.hasScheme &&
                                (uri.scheme == 'http' || uri.scheme == 'https');
                            return ok ? null : l10n.calendarCreateLinkInvalid;
                          },
                          onChanged: (_) => _clearServerError('url'),
                        ),
                      ),
                      const SizedBox(height: FUITokens.gap14),
                      _LabeledField(
                        label: l10n.calendarEventDescriptionLabel,
                        errorText: _serverError('description'),
                        child: TextFormField(
                          controller: _descriptionController,
                          enabled: !_submitting,
                          minLines: 4,
                          maxLines: 8,
                          maxLength: 5000,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          decoration: _inputDecoration(
                            context,
                            hintText: l10n.calendarCreateDescriptionHint,
                            errorText: _serverError('description'),
                          ),
                          onChanged: (_) => _clearServerError('description'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: FUITokens.gap20),
                  FUIButton(
                    label: widget.isEditing
                        ? l10n.calendarEditSubmit
                        : l10n.calendarCreateSubmit,
                    icon: FUIIcons.check,
                    fullWidth: true,
                    loading: _submitting,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _clearServerError(String field) {
    if (!_serverErrors.containsKey(field)) return;
    setState(() {
      _serverErrors = _withoutKeys(_serverErrors, {field});
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 表单卡片与字段
// ═══════════════════════════════════════════════════════════════════════════

/// 与事件详情页一致的圆角卡片，承载一组相关字段。
class _FormCard extends StatelessWidget {
  const _FormCard({required this.children, this.title, this.icon});

  final List<Widget> children;
  final String? title;
  final IconData? icon;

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
          if (title != null) ...[
            Row(
              children: [
                Icon(icon, size: FUITokens.iconSm, color: colors.textTertiary),
                const SizedBox(width: FUITokens.gap6),
                Text(
                  title!,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: FUITokens.gap12),
          ],
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: FUITokens.gap14),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// 带标签、必填标记与错误提示的字段容器。
class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.child,
    this.required = false,
    this.errorText,
  });

  final String label;
  final Widget child;
  final bool required;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (required) ...[
              const SizedBox(width: FUITokens.gap4),
              Text(
                '*',
                style: TextStyle(
                  color: colors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: FUITokens.gap4),
              Text(
                l10n.verifyRequestRequiredMark,
                style: TextStyle(color: colors.textTertiary, fontSize: 11),
              ),
            ],
          ],
        ),
        const SizedBox(height: FUITokens.gap6),
        child,
        if (errorText != null) ...[
          const SizedBox(height: FUITokens.gap6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(FUIIcons.error, size: 14, color: colors.danger),
              const SizedBox(width: FUITokens.gap4),
              Expanded(
                child: Text(
                  errorText!,
                  style: TextStyle(color: colors.danger, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 「全天事件」开关行：标题 + 说明 + 右侧 Switch。
class _AllDayTile extends StatelessWidget {
  const _AllDayTile({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: colors.surfaceAlt,
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        onTap: enabled ? () => onChanged(!value) : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            FUITokens.gap12,
            FUITokens.gap10,
            FUITokens.gap8,
            FUITokens.gap10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusMd),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Icon(
                FUIIcons.calendar,
                size: FUITokens.iconMd,
                color: value ? colors.primary : colors.textSecondary,
              ),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.calendarCreateAllDay,
                      style: TextStyle(
                        color: enabled
                            ? colors.textPrimary
                            : colors.textDisabled,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.calendarCreateAllDayHint,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FUITokens.gap8),
              Switch.adaptive(
                value: value,
                onChanged: enabled ? onChanged : null,
                activeThumbColor: colors.primary,
                activeTrackColor: colors.primarySoft,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一行「日期 + 时间」选择器。
class _DateTimeRow extends StatelessWidget {
  const _DateTimeRow({
    required this.label,
    required this.dateText,
    required this.timeText,
    required this.enabled,
    required this.onPickDate,
    required this.onPickTime,
    this.errorText,
  });

  final String label;
  final String dateText;

  /// 为 null 表示全天事件，不显示时间按钮。
  final String? timeText;
  final bool enabled;
  final String? errorText;
  final VoidCallback onPickDate;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: FUITokens.gap6),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _PickerButton(
                icon: FUIIcons.calendar,
                text: dateText,
                enabled: enabled,
                onTap: onPickDate,
              ),
            ),
            if (timeText != null) ...[
              const SizedBox(width: FUITokens.gap8),
              Expanded(
                flex: 2,
                child: _PickerButton(
                  icon: FluentIcons.clock_24_regular,
                  text: timeText!,
                  enabled: enabled,
                  onTap: onPickTime,
                ),
              ),
            ],
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: FUITokens.gap6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(FUIIcons.error, size: 14, color: colors.danger),
              const SizedBox(width: FUITokens.gap4),
              Expanded(
                child: Text(
                  errorText!,
                  style: TextStyle(color: colors.danger, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _PickerButton extends StatelessWidget {
  const _PickerButton({
    required this.icon,
    required this.text,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.surfaceAlt,
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        onTap: enabled ? onTap : null,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: FUITokens.gap12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusMd),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Icon(icon, size: FUITokens.iconMd, color: colors.textSecondary),
              const SizedBox(width: FUITokens.gap8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: enabled ? colors.textPrimary : colors.textDisabled,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                FUIIcons.chevronDown,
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

/// 分类选择：横向滚动的彩色圆点胶囊，点选即选中，再点一次取消。
class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({
    required this.categories,
    required this.selectedId,
    required this.enabled,
    required this.onChanged,
  });

  final List<CalendarCategory> categories;
  final int? selectedId;
  final bool enabled;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Wrap(
      spacing: FUITokens.gap8,
      runSpacing: FUITokens.gap8,
      children: [
        for (final category in categories)
          _CategoryChip(
            category: category,
            selected: category.id == selectedId,
            enabled: enabled,
            onTap: () => onChanged(category.id == selectedId ? null : category.id),
            unselectedColor: colors.surfaceAlt,
            borderColor: colors.border,
            textColor: colors.textPrimary,
          ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.selected,
    required this.enabled,
    required this.onTap,
    required this.unselectedColor,
    required this.borderColor,
    required this.textColor,
  });

  final CalendarCategory category;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Color unselectedColor;
  final Color borderColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final accent =
        CalendarColors.parseHex(category.color) ?? context.colors.primary;
    return Material(
      color: selected ? accent.withValues(alpha: 0.14) : unselectedColor,
      borderRadius: BorderRadius.circular(FUITokens.radiusFull),
      child: InkWell(
        borderRadius: BorderRadius.circular(FUITokens.radiusFull),
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: FUITokens.gap12,
            vertical: FUITokens.gap8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FUITokens.radiusFull),
            border: Border.all(
              color: selected ? accent : borderColor,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: FUITokens.gap6),
              Text(
                category.name,
                style: TextStyle(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: FUITokens.gap4),
                Icon(FUIIcons.check, size: 14, color: accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 与 [FUITextField] 视觉一致的输入框装饰（支持多行与错误态）。
InputDecoration _inputDecoration(
  BuildContext context, {
  String? hintText,
  String? errorText,
  IconData? prefixIcon,
}) {
  final colors = context.colors;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(FUITokens.radiusMd),
    borderSide: BorderSide(color: colors.border),
  );
  return InputDecoration(
    hintText: hintText,
    filled: true,
    fillColor: colors.surfaceAlt,
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: FUITokens.iconMd, color: colors.textSecondary),
    prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    border: border,
    enabledBorder: border,
    disabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: colors.primary, width: 1.4),
    ),
    // 错误提示由外层 [_LabeledField] 统一渲染，这里只切换边框颜色。
    errorText: errorText == null ? null : '',
    errorStyle: const TextStyle(height: 0, fontSize: 0),
    errorBorder: border.copyWith(
      borderSide: BorderSide(color: colors.danger, width: 1.2),
    ),
    focusedErrorBorder: border.copyWith(
      borderSide: BorderSide(color: colors.danger, width: 1.4),
    ),
  );
}
