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

/// 注册表单的控制器。
///
/// 字段按论坛扩展开关动态显示：
/// - `setNicknameOnRegistration`（flarum-nicknames）→ 显示昵称字段；
/// - `referralEnabled`（linkrobins-referral）→ 显示邀请码字段，
///   `referralRequired` 时必填；
/// - `turnstileSignup`（flectar-turnstile）→ 需要人机验证 token，
///   当前客户端尚无 WebView 渲染能力，由页面层决定回退策略。
class RegisterController extends GetxController {
  RegisterController({this.onRegisterSuccess});

  /// 注册并自动登录成功后的回调（由页面层决定如何关闭页面）。
  final Future<void> Function()? onRegisterSuccess;

  final repo = getIt<UserRepo>();

  String username = '';
  String email = '';
  String nickname = '';
  String inviteCode = '';
  String password = '';
  String confirmPassword = '';

  final RxBool obscurePassword = true.obs;
  final RxBool obscureConfirmPassword = true.obs;

  /// 字段级错误（来自服务端 422 `validationErrors` 或本地校验）。
  final RxMap<String, String> fieldErrors = <String, String>{}.obs;

  bool isLoading = false;

  ForumExtensionFlags get _extensions =>
      getIt<ForumRepository>().cachedForumInfo?.extensions ??
      const ForumExtensionFlags();

  bool get showNickname => _extensions.setNicknameOnRegistration;
  bool get showInviteCode => _extensions.referralEnabled;
  bool get inviteCodeRequired => _extensions.referralRequired;
  bool get requiresTurnstile => _extensions.turnstileSignup;

  /// 当前客户端无法完成 Turnstile 挑战（无 WebView 渲染能力）。
  bool get turnstileBlocked => requiresTurnstile;

  void togglePasswordVisible() {
    obscurePassword.value = !obscurePassword.value;
  }

  void toggleConfirmPasswordVisible() {
    obscureConfirmPassword.value = !obscureConfirmPassword.value;
  }

  String? errorFor(String field) {
    final value = fieldErrors[field];
    return value == null || value.isEmpty ? null : value;
  }

  void _setLoading(bool value) {
    isLoading = value;
    update(['register_form']);
  }

  /// 本地校验；返回是否通过。错误写入 [fieldErrors]。
  bool _validateLocally(AppLocalizations l10n) {
    final errors = <String, String>{};
    final name = username.trim();
    if (name.isEmpty) {
      errors['username'] = l10n.registerUsernameRequired;
    } else if (name.length < 3 || name.length > 30) {
      errors['username'] = l10n.registerUsernameLength;
    } else if (!RegExp(r'^[A-Za-z0-9_.-]+$').hasMatch(name)) {
      errors['username'] = l10n.registerUsernameFormat;
    }

    final mail = email.trim();
    if (mail.isEmpty) {
      errors['email'] = l10n.registerEmailRequired;
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) {
      errors['email'] = l10n.registerEmailFormat;
    }

    if (showNickname && nickname.trim().isEmpty) {
      errors['nickname'] = l10n.registerNicknameRequired;
    }

    if (showInviteCode && inviteCodeRequired && inviteCode.trim().isEmpty) {
      errors['inviteCode'] = l10n.registerInviteCodeRequired;
    }

    if (password.isEmpty) {
      errors['password'] = l10n.registerPasswordRequired;
    } else if (password.length < 8) {
      errors['password'] = l10n.registerPasswordLength;
    }

    if (confirmPassword != password) {
      errors['confirmPassword'] = l10n.registerPasswordMismatch;
    }

    fieldErrors.assignAll(errors);
    return errors.isEmpty;
  }

  /// 把服务端 422 的字段错误合并进来（服务端优先）。
  void _applyServerErrors(Map<String, String> errors) {
    if (errors.isEmpty) return;
    final merged = Map<String, String>.from(fieldErrors);
    for (final entry in errors.entries) {
      merged[_normalizeField(entry.key)] = entry.value;
    }
    fieldErrors.assignAll(merged);
  }

  /// 服务端字段名 → 表单字段名。
  static String _normalizeField(String key) {
    final lower = key.toLowerCase();
    if (lower == 'invitecode' || lower == 'invite_code') return 'inviteCode';
    if (lower == 'confirmpassword') return 'confirmPassword';
    return lower;
  }

  Future<void> startRegister(BuildContext context) async {
    if (isLoading) return;
    final l10n = AppLocalizations.of(context)!;
    fieldErrors.clear();

    if (!_validateLocally(l10n)) {
      update(['register_form']);
      return;
    }

    if (turnstileBlocked) {
      await shared.SharedDialog.showConfirmDialog(
        context,
        title: l10n.registerTitle,
        content: l10n.registerTurnstileUnsupported,
        cancelText: '',
        confirmText: l10n.commonActionConfirm,
        variant: shared.SharedDialogVariant.warning,
      );
      return;
    }

    _setLoading(true);
    try {
      final result = await repo.register(
        username: username.trim(),
        email: email.trim(),
        password: password,
        nickname: showNickname ? nickname.trim() : null,
        inviteCode: showInviteCode ? inviteCode.trim() : null,
      );

      if (!context.mounted) return;

      if (result.isFailure) {
        final error = result.error!;
        if (error.type == RepoErrorType.validation) {
          _applyServerErrors(error.validationErrors);
          // 服务端可能只给顶层 detail（如「注册已关闭」），没有字段级错误。
          if (error.validationErrors.isEmpty) {
            await _showFailedDialog(context, error.detail ?? error.message);
          }
        } else {
          await _showFailedDialog(context, _describeError(l10n, error));
        }
        return;
      }

      if (!repo.isLogin) {
        // 账号已创建但自动登录失败：提示用户手动登录。
        await shared.SharedDialog.showConfirmDialog(
          context,
          title: l10n.registerSuccessTitle,
          content: l10n.registerSuccessLoginManually,
          cancelText: '',
          confirmText: l10n.commonActionConfirm,
          variant: shared.SharedDialogVariant.success,
        );
        if (!context.mounted) return;
        Navigator.of(context).pop();
        return;
      }

      await onRegisterSuccess?.call();
    } catch (e, st) {
      LogUtil.errorE('[RegisterPage] Failed to register.', e, st);
      if (!context.mounted) return;
      await _showFailedDialog(context, l10n.registerFailed);
    } finally {
      if (context.mounted) _setLoading(false);
    }
  }

  String _describeError(AppLocalizations l10n, RepoError error) {
    return switch (error.type) {
      RepoErrorType.network => l10n.registerFailedNetwork,
      RepoErrorType.timeout => l10n.registerFailedNetwork,
      RepoErrorType.forbidden => l10n.registerFailedClosed,
      RepoErrorType.notFound => l10n.registerFailedClosed,
      _ => error.detail?.isNotEmpty == true ? error.detail! : l10n.registerFailed,
    };
  }

  Future<void> _showFailedDialog(BuildContext context, String message) {
    final l10n = AppLocalizations.of(context)!;
    return shared.SharedDialog.showConfirmDialog(
      context,
      title: l10n.registerFailed,
      content: message,
      cancelText: '',
      confirmText: l10n.commonActionConfirm,
      variant: shared.SharedDialogVariant.danger,
    );
  }
}
