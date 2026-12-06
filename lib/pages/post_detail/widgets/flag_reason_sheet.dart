/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:fin_ui/fin_ui.dart';

/// 举报结果：[reason] 是 flarum-flags 的标准原因标识，[detail] 是用户补充说明。
class FlagReasonResult {
  const FlagReasonResult({required this.reason, this.detail});
  final String reason;
  final String? detail;
}

/// 举报原因选择弹窗（flarum-flags）。
///
/// 原因列表与 Flarum 前端保持一致：`off_topic` / `inappropriate` / `spam` /
/// `illegal` / `other`。选择 `other` 时必须填写说明。
class FlagReasonSheet extends StatefulWidget {
  const FlagReasonSheet({super.key});

  static Future<FlagReasonResult?> show(BuildContext context) {
    return showModalBottomSheet<FlagReasonResult>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const FlagReasonSheet(),
    );
  }

  @override
  State<FlagReasonSheet> createState() => _FlagReasonSheetState();
}

class _FlagReasonSheetState extends State<FlagReasonSheet> {
  static const List<String> _reasons = [
    'off_topic',
    'inappropriate',
    'spam',
    'illegal',
    'other',
  ];

  String? _selected;
  final TextEditingController _detailController = TextEditingController();
  bool _submitted = false;

  @override
  void dispose() {
    _detailController.dispose();
    super.dispose();
  }

  bool get _needsDetail => _selected == 'other';

  bool get _canSubmit {
    if (_selected == null) return false;
    if (_needsDetail && _detailController.text.trim().isEmpty) return false;
    return true;
  }

  String _reasonLabel(AppLocalizations l10n, String reason) => switch (reason) {
    'off_topic' => l10n.postFlagReasonOffTopic,
    'inappropriate' => l10n.postFlagReasonInappropriate,
    'spam' => l10n.postFlagReasonSpam,
    'illegal' => l10n.postFlagReasonIllegal,
    _ => l10n.postFlagReasonOther,
  };

  String _reasonDescription(AppLocalizations l10n, String reason) =>
      switch (reason) {
        'off_topic' => l10n.postFlagReasonOffTopicDesc,
        'inappropriate' => l10n.postFlagReasonInappropriateDesc,
        'spam' => l10n.postFlagReasonSpamDesc,
        'illegal' => l10n.postFlagReasonIllegalDesc,
        _ => l10n.postFlagReasonOtherDesc,
      };

  void _submit() {
    setState(() => _submitted = true);
    if (!_canSubmit) return;
    final detail = _detailController.text.trim();
    Navigator.of(context).pop(
      FlagReasonResult(
        reason: _selected!,
        detail: detail.isEmpty ? null : detail,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              FUITokens.pagePadding,
              FUITokens.gap4,
              FUITokens.pagePadding,
              FUITokens.gap12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.textTertiary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: FUITokens.gap12),
                Row(
                  children: [
                    Icon(ForumIcons.flag, size: 20, color: colors.danger),
                    const SizedBox(width: FUITokens.gap8),
                    Expanded(
                      child: Text(
                        l10n.postFlagSheetTitle,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: FUITokens.gap4),
                Text(
                  l10n.postFlagSheetSubtitle,
                  style: TextStyle(color: colors.textTertiary, fontSize: 12),
                ),
                const SizedBox(height: FUITokens.gap12),
                for (final reason in _reasons) ...[
                  _ReasonTile(
                    label: _reasonLabel(l10n, reason),
                    description: _reasonDescription(l10n, reason),
                    selected: _selected == reason,
                    onTap: () => setState(() {
                      _selected = reason;
                      _submitted = false;
                    }),
                  ),
                  const SizedBox(height: FUITokens.gap8),
                ],
                if (_needsDetail) ...[
                  const SizedBox(height: FUITokens.gap4),
                  TextField(
                    controller: _detailController,
                    maxLines: 3,
                    minLines: 2,
                    textInputAction: TextInputAction.newline,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(color: colors.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: l10n.postFlagDetailHint,
                      hintStyle: TextStyle(color: colors.textTertiary),
                      filled: true,
                      fillColor: colors.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
                        borderSide: BorderSide(
                          color: colors.primary,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                  if (_submitted && _detailController.text.trim().isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: FUITokens.gap6),
                      child: Text(
                        l10n.postFlagDetailRequired,
                        style: TextStyle(color: colors.danger, fontSize: 12),
                      ),
                    ),
                ],
                const SizedBox(height: FUITokens.gap16),
                Row(
                  children: [
                    Expanded(
                      child: FUIButton(
                        label: l10n.commonActionCancel,
                        variant: FUIButtonVariant.ghost,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: FUITokens.gap8),
                    Expanded(
                      child: FUIButton(
                        label: l10n.postActionFlag,
                        icon: ForumIcons.flag,
                        variant: FUIButtonVariant.danger,
                        onPressed: _selected == null ? null : _submit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReasonTile extends StatelessWidget {
  const _ReasonTile({
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: selected ? colors.primarySoft : colors.surfaceAlt,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        side: BorderSide(
          color: selected
              ? colors.primary.withValues(alpha: 0.35)
              : colors.border,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FUITokens.gap12,
            vertical: FUITokens.gap10,
          ),
          child: Row(
            children: [
              Icon(
                selected ? FUIIcons.check : FUIIcons.circleFilled,
                size: 18,
                color: selected ? colors.primary : colors.textTertiary,
              ),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
