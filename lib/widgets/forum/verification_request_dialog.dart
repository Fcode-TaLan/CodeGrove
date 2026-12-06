/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/user/controllers/user_profile_controller.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/snackbar_utils.dart';

/// 申请认证的结果。
class VerificationRequestOutcome {
  const VerificationRequestOutcome._({required this.submitted, this.error});

  /// 已成功提交。
  const VerificationRequestOutcome.submitted() : this._(submitted: true);

  /// 用户取消。
  const VerificationRequestOutcome.cancelled() : this._(submitted: false);

  /// 提交失败（[error] 为服务端返回的具体错误）。
  const VerificationRequestOutcome.failed(RepoError error)
    : this._(submitted: false, error: error);

  final bool submitted;
  final RepoError? error;
}

/// 「申请认证」对话框（ramon-verified）。
///
/// 本站申请流程只要求填写**申请理由**（必填，最长 1000 字，服务端截断），
/// 不在客户端收集证件类型 / 证件文件；数据层 `requestVerification`
/// 仍保留 `documentType` / `documentPath` 参数以兼容服务端协议。
///
/// 用法：
/// ```dart
/// final outcome = await VerificationRequestDialog.show(context, controller);
/// ```
class VerificationRequestDialog extends StatefulWidget {
  const VerificationRequestDialog._({required this.controller});

  final UserProfileController controller;

  /// 理由长度上限（服务端 `VerificationRequestService` 截断阈值）。
  static const int maxReasonLength = 1000;

  static Future<VerificationRequestOutcome> show(
    BuildContext context,
    UserProfileController controller,
  ) async {
    final result = await showDialog<VerificationRequestOutcome>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => VerificationRequestDialog._(controller: controller),
    );
    return result ?? const VerificationRequestOutcome.cancelled();
  }

  @override
  State<VerificationRequestDialog> createState() =>
      _VerificationRequestDialogState();
}

class _VerificationRequestDialogState extends State<VerificationRequestDialog> {
  late final TextEditingController _reasonController;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  // ─────────────────────────── 交互 ───────────────────────────

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() => _errorText = l10n.verifyRequestReasonRequired);
      return;
    }
    if (reason.length > VerificationRequestDialog.maxReasonLength) {
      setState(
        () => _errorText = l10n.verifyRequestReasonTooLong(
          VerificationRequestDialog.maxReasonLength,
        ),
      );
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final result = await widget.controller.requestVerification(
      reason: reason,
      documentType: '',
      documentPath: '',
    );
    if (!mounted) return;
    if (result.isSuccess) {
      SnackbarUtils.showSuccess(msg: l10n.userVerifyRequestSuccess);
      Navigator.of(context).pop(const VerificationRequestOutcome.submitted());
      return;
    }
    LogUtil.warn(
      '[VerificationRequest] submit failed: ${result.error?.message}',
    );
    setState(() {
      _submitting = false;
      _errorText = _describeError(result.error, l10n.userVerifyRequestFailed);
    });
  }

  /// 把服务端 422 文案映射为用户可读提示；字段级错误优先，其次 detail。
  String _describeError(RepoError? error, String fallback) {
    if (error == null) return fallback;
    for (final key in const ['status', 'reason']) {
      final text = error.validationErrors[key]?.trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    final detail = error.detail?.trim() ?? '';
    if (detail.isNotEmpty && error.type != RepoErrorType.network) return detail;
    return fallback;
  }

  // ─────────────────────────── 视图 ───────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final maxDialogHeight = MediaQuery.sizeOf(context).height - 48;
    final reasonLength = _reasonController.text.characters.length;

    return PopScope(
      canPop: !_submitting,
      child: Dialog(
        backgroundColor: colors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FUITokens.radiusXl),
          side: BorderSide(color: colors.border),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: 280,
            maxWidth: 440,
            maxHeight: maxDialogHeight,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(FUITokens.gap20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DialogHeader(title: l10n.userVerifyRequestTitle),
                const SizedBox(height: FUITokens.gap12),
                Text(
                  l10n.verifyRequestIntro,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: FUITokens.gap16),
                _ReasonField(
                  controller: _reasonController,
                  enabled: !_submitting,
                  length: reasonLength,
                  maxLength: VerificationRequestDialog.maxReasonLength,
                  errorText: _errorText,
                  onChanged: () => setState(() {}),
                ),
                const SizedBox(height: FUITokens.gap20),
                Row(
                  children: [
                    Expanded(
                      child: FUIButton(
                        label: l10n.commonActionCancel,
                        variant: FUIButtonVariant.secondary,
                        onPressed: _submitting
                            ? null
                            : () => Navigator.of(context).pop(
                                const VerificationRequestOutcome.cancelled(),
                              ),
                      ),
                    ),
                    const SizedBox(width: FUITokens.gap10),
                    Expanded(
                      child: FUIButton(
                        label: l10n.verifyRequestSubmit,
                        icon: ForumIcons.verified,
                        loading: _submitting,
                        onPressed: _submitting ? null : _submit,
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

// ═══════════════════════════════════════════════════════════════════════════
// 子组件
// ═══════════════════════════════════════════════════════════════════════════

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: colors.primarySoft,
            borderRadius: BorderRadius.circular(FUITokens.radiusMd),
          ),
          child: Icon(
            ForumIcons.verifiedFilled,
            size: FUITokens.iconMd,
            color: colors.primary,
          ),
        ),
        const SizedBox(width: FUITokens.gap12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReasonField extends StatelessWidget {
  const _ReasonField({
    required this.controller,
    required this.enabled,
    required this.length,
    required this.maxLength,
    required this.onChanged,
    this.errorText,
  });

  final TextEditingController controller;
  final bool enabled;
  final int length;
  final int maxLength;
  final VoidCallback onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final hasError = errorText != null && errorText!.isNotEmpty;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      borderSide: BorderSide(color: hasError ? colors.danger : colors.border),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: l10n.verifyRequestReasonLabel,
                  children: [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: colors.danger),
                    ),
                  ],
                ),
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$length / $maxLength',
              style: TextStyle(
                color: length > maxLength ? colors.danger : colors.textTertiary,
                fontSize: 11,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: FUITokens.gap6),
        TextField(
          controller: controller,
          enabled: enabled,
          autofocus: true,
          minLines: 4,
          maxLines: 7,
          maxLength: maxLength,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          onChanged: (_) => onChanged(),
          buildCounter:
              (_, {required currentLength, required isFocused, maxLength}) =>
                  null,
          decoration: InputDecoration(
            hintText: l10n.verifyRequestReasonHint,
            hintMaxLines: 3,
            filled: true,
            fillColor: colors.surfaceAlt,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: border,
            enabledBorder: border,
            disabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(
                color: hasError ? colors.danger : colors.primary,
                width: 1.4,
              ),
            ),
          ),
          style: TextStyle(color: colors.textPrimary, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: FUITokens.gap4),
        Text(
          hasError ? errorText! : l10n.verifyRequestReasonRequiredHint(maxLength),
          style: TextStyle(
            color: hasError ? colors.danger : colors.textTertiary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

/// 一站式入口：弹出对话框、处理结果提示，并刷新资料。
///
/// 返回 `true` 表示申请已提交。
Future<bool> showVerificationRequestFlow(
  BuildContext context,
  UserProfileController controller,
) async {
  final outcome = await VerificationRequestDialog.show(context, controller);
  if (!context.mounted) return false;
  switch (outcome) {
    case VerificationRequestOutcome(submitted: true):
      await controller.load(force: true);
      return true;
    case VerificationRequestOutcome(error: final error?):
      // 对话框内部已展示错误；此处仅兜底记录。
      LogUtil.warn('[VerificationRequest] flow failed: ${error.message}');
      return false;
    default:
      return false;
  }
}
