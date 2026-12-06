/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */

import 'package:flutter/material.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/user_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:get/get.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/utils/shared_dialog.dart' as shared;

class LoginController extends GetxController {
  LoginController({
    this.onLoginSuccessCallback,
    this.closeToRootOnSuccess = true,
  });

  String account = "";
  String password = "";
  RxBool autoRelogin = true.obs;
  RxBool obscurePassword = true.obs;
  final Future<void> Function(UserInfo user)? onLoginSuccessCallback;
  final bool closeToRootOnSuccess;

  final repo = getIt<UserRepo>();
  bool isLoading = false;

  ForumExtensionFlags get _extensions =>
      getIt<ForumRepository>().cachedForumInfo?.extensions ??
      const ForumExtensionFlags();

  /// 论坛要求登录也过 Turnstile（flectar-turnstile `signin`），
  /// 当前客户端无 WebView 渲染能力，无法取得 token。
  bool get turnstileBlocked => _extensions.turnstileSignin;

  void togglePasswordVisible() {
    obscurePassword.value = !obscurePassword.value;
  }

  void _setLoading(bool value) {
    isLoading = value;
    update(["password_login"]);
  }

  Future<void> startLogin(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    if (account.isEmpty || password.isEmpty) {
      await shared.SharedDialog.showConfirmDialog(
        context,
        title: l10n.authLogin,
        content: l10n.authEmptyCredential,
        cancelText: '',
        confirmText: l10n.commonActionConfirm,
        variant: shared.SharedDialogVariant.warning,
      );
      return;
    }

    _setLoading(true);
    var clearLoadingInFinally = true;

    if (turnstileBlocked) {
      // 先给出明确原因，再尝试登录：若服务端对登录的 Turnstile 校验
      // 未真正生效（例如管理员豁免），用户仍能登录成功。
      LogUtil.warn(
        '[LoginPage] Turnstile is enabled for sign-in; attempting login anyway.',
      );
    }

    try {
      var outcome = await repo.loginWithTwoFactor(
        account,
        password,
        remember: autoRelogin.value,
      );

      // 账号开启了两步验证（ianm-twofactor）：弹出令牌输入框，
      // 携带用户输入的动态码 / 恢复码重试，直到成功、用户取消
      // 或出现其他错误。
      while (outcome.needsTwoFactor) {
        if (!context.mounted) return;
        final token = await _askTwoFactorToken(
          context,
          incorrect: outcome.failure == LoginFailure.twoFactorIncorrect,
        );
        if (token == null) return; // 用户取消
        if (!context.mounted) return;
        _setLoading(true);
        outcome = await repo.loginWithTwoFactor(
          account,
          password,
          twoFactorToken: token,
          remember: autoRelogin.value,
        );
      }

      if (!context.mounted) return;
      if (outcome.isFailure) {
        LogUtil.error(
          "[LoginPage] Login failed: ${outcome.failure?.name ?? 'unknown'}",
        );
        await _showLoginFailedDialog(
          context,
          message: switch (outcome.failure) {
            LoginFailure.userInfo => l10n.authUserInfoError,
            _ =>
              turnstileBlocked
                  ? l10n.loginTurnstileUnsupported
                  : l10n.authLoginFailed,
          },
        );
        return;
      }

      if (repo.user == null) {
        LogUtil.error("[LoginPage] Empty user info response.");
        await _showLoginFailedDialog(context, message: l10n.authUserInfoError);
        return;
      }

      SnackbarUtils.showSuccess(
        msg: l10n.authLoginSuccess(repo.user?.displayName ?? ""),
      );
      await onLoginSuccess(repo.user!);
      Get.forceAppUpdate();

      if (!context.mounted) return;
      _setLoading(false);
      clearLoadingInFinally = false;
      if (closeToRootOnSuccess) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        FuiNavigation.closeCurrent(context, force: true);
      }
    } catch (e, st) {
      LogUtil.errorE("[LoginPage] Failed to login.", e, st);
      if (!context.mounted) return;
      await _showLoginFailedDialog(context, message: l10n.authLoginFailed);
    } finally {
      if (clearLoadingInFinally) {
        _setLoading(false);
      }
    }
  }

  Future<void> _showLoginFailedDialog(
    BuildContext context, {
    required String message,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return shared.SharedDialog.showConfirmDialog(
      context,
      title: l10n.authLoginFailed,
      content: message,
      cancelText: '',
      confirmText: l10n.commonActionConfirm,
      variant: shared.SharedDialogVariant.danger,
    );
  }

  /// 弹出两步验证令牌输入框。
  ///
  /// 返回用户输入的令牌（动态码或恢复码，去除空白）；用户取消返回 `null`。
  /// [incorrect] 为 true 时在对话框内提示「上一次输入的令牌不正确」。
  Future<String?> _askTwoFactorToken(
    BuildContext context, {
    required bool incorrect,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    try {
      final confirmed = await shared.SharedDialog.showContentDialog(
        context,
        title: l10n.twoFactorLoginTitle,
        content: _TwoFactorTokenContent(
          controller: controller,
          showIncorrectHint: incorrect,
        ),
        cancelText: l10n.commonActionCancel,
        confirmText: l10n.twoFactorLoginConfirm,
        icon: ForumIcons.shieldKey,
      );
      if (!confirmed) return null;
      final token = controller.text.replaceAll(RegExp(r'\s+'), '');
      return token.isEmpty ? null : token;
    } finally {
      controller.dispose();
    }
  }

  Future<void> onLoginSuccess(UserInfo user) {
    return onLoginSuccessCallback?.call(user) ?? Future.sync(() {});
  }

  void _initData() {
    update(["password_login"]);
  }

  void onTap() {}

  @override
  void onReady() {
    super.onReady();
    _initData();
  }
}

/// 两步验证令牌输入框内容：说明 + 输入框 + （可选）「上一次输入不正确」提示。
class _TwoFactorTokenContent extends StatelessWidget {
  const _TwoFactorTokenContent({
    required this.controller,
    required this.showIncorrectHint,
  });

  final TextEditingController controller;
  final bool showIncorrectHint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.twoFactorLoginIntro,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          if (showIncorrectHint) ...[
            const SizedBox(height: FUITokens.gap10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  ForumIcons.warning,
                  size: FUITokens.iconSm,
                  color: colors.danger,
                ),
                const SizedBox(width: FUITokens.gap6),
                Expanded(
                  child: Text(
                    l10n.twoFactorLoginIncorrect,
                    style: TextStyle(
                      color: colors.danger,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: FUITokens.gap12),
          FUITextField(
            controller: controller,
            label: l10n.twoFactorLoginTokenLabel,
            hintText: l10n.twoFactorLoginTokenHint,
            prefixIcon: ForumIcons.key,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
          ),
          const SizedBox(height: FUITokens.gap8),
          Text(
            l10n.twoFactorLoginBackupHint,
            style: TextStyle(
              color: colors.textTertiary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
