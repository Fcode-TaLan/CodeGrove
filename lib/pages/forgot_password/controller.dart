import 'package:flutter/material.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/repository/user_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/shared_dialog.dart' as shared;
import 'package:get/get.dart';

/// 忘记密码（请求重置链接）的控制器。
///
/// 对应 Flarum 的 `POST /api/forgot`：服务端无论邮箱是否存在都返回成功，
/// 以避免账号枚举，因此成功态的文案是「如果该邮箱已注册，你会收到邮件」。
class ForgotPasswordController extends GetxController {
  ForgotPasswordController();

  final repo = getIt<UserRepo>();

  String email = '';
  bool isLoading = false;

  /// 已成功提交（展示「请查收邮件」态）。
  bool sent = false;

  /// 字段级错误（本地校验或服务端 422）。
  final RxMap<String, String> fieldErrors = <String, String>{}.obs;

  ForumExtensionFlags get _extensions =>
      getIt<ForumRepository>().cachedForumInfo?.extensions ??
      const ForumExtensionFlags();

  /// 论坛要求忘记密码也过 Turnstile，但当前客户端无 WebView 渲染能力。
  bool get turnstileBlocked => _extensions.turnstileForgot;

  String? errorFor(String field) {
    final value = fieldErrors[field];
    return value == null || value.isEmpty ? null : value;
  }

  void _setLoading(bool value) {
    isLoading = value;
    update(['forgot_password_form']);
  }

  bool _validateLocally(AppLocalizations l10n) {
    final errors = <String, String>{};
    final mail = email.trim();
    if (mail.isEmpty) {
      errors['email'] = l10n.forgotPasswordEmailRequired;
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) {
      errors['email'] = l10n.registerEmailFormat;
    }
    fieldErrors.assignAll(errors);
    return errors.isEmpty;
  }

  Future<void> submit(BuildContext context) async {
    if (isLoading) return;
    final l10n = AppLocalizations.of(context)!;
    fieldErrors.clear();

    if (!_validateLocally(l10n)) {
      update(['forgot_password_form']);
      return;
    }

    _setLoading(true);
    try {
      final result = await repo.requestPasswordReset(email: email.trim());
      if (!context.mounted) return;

      if (result.isFailure) {
        final error = result.error!;
        if (error.type == RepoErrorType.validation &&
            error.validationErrors.isNotEmpty) {
          fieldErrors.assignAll({
            for (final entry in error.validationErrors.entries)
              entry.key.toLowerCase(): entry.value,
          });
          update(['forgot_password_form']);
        } else {
          await _showFailedDialog(context, _describeError(l10n, error));
        }
        return;
      }

      sent = true;
    } catch (e, st) {
      LogUtil.errorE('[ForgotPasswordPage] Failed to request reset.', e, st);
      if (!context.mounted) return;
      await _showFailedDialog(context, l10n.forgotPasswordFailed);
    } finally {
      if (context.mounted) _setLoading(false);
    }
  }

  /// 回到输入态（换一个邮箱再试）。
  void reset() {
    sent = false;
    fieldErrors.clear();
    update(['forgot_password_form']);
  }

  String _describeError(AppLocalizations l10n, RepoError error) {
    return switch (error.type) {
      RepoErrorType.network => l10n.forgotPasswordFailedNetwork,
      RepoErrorType.timeout => l10n.forgotPasswordFailedNetwork,
      RepoErrorType.forbidden => l10n.registerFailedClosed,
      RepoErrorType.notFound => l10n.registerFailedClosed,
      _ => error.detail?.isNotEmpty == true
          ? error.detail!
          : l10n.forgotPasswordFailed,
    };
  }

  Future<void> _showFailedDialog(BuildContext context, String message) {
    final l10n = AppLocalizations.of(context)!;
    return shared.SharedDialog.showConfirmDialog(
      context,
      title: l10n.forgotPasswordFailed,
      content: message,
      cancelText: '',
      confirmText: l10n.commonActionConfirm,
      variant: shared.SharedDialogVariant.danger,
    );
  }
}
