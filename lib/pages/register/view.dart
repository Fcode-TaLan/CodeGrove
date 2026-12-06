import 'package:flutter/material.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/register/controller.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// 应用内注册页。
///
/// 字段按论坛扩展开关动态显示（见 [RegisterController]）。
/// 注册成功后由 `SessionRepository` 自动登录，并通过 [onRegisterSuccess]
/// 回调让调用方决定如何关闭页面（与 [LoginPage] 的约定一致）。
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.embedded = false, this.onRegisterSuccess});

  final bool embedded;
  final Future<void> Function()? onRegisterSuccess;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  late final String _tag;
  late final RegisterController controller;
  late final TextEditingController usernameController;
  late final TextEditingController emailController;
  late final TextEditingController nicknameController;
  late final TextEditingController inviteCodeController;
  late final TextEditingController passwordController;
  late final TextEditingController confirmPasswordController;

  @override
  void initState() {
    super.initState();
    _tag = 'RegisterPage:${identityHashCode(this)}';
    controller = Get.put(
      RegisterController(onRegisterSuccess: widget.onRegisterSuccess),
      tag: _tag,
    );
    usernameController = TextEditingController();
    emailController = TextEditingController();
    nicknameController = TextEditingController();
    inviteCodeController = TextEditingController();
    passwordController = TextEditingController();
    confirmPasswordController = TextEditingController();
  }

  @override
  void dispose() {
    usernameController.dispose();
    emailController.dispose();
    nicknameController.dispose();
    inviteCodeController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    if (Get.isRegistered<RegisterController>(tag: _tag)) {
      Get.delete<RegisterController>(tag: _tag);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<RegisterController>(
      tag: _tag,
      id: 'register_form',
      builder: (controller) => PopScope(
        canPop: !controller.isLoading,
        child: Scaffold(
          backgroundColor: context.colors.background,
          body: FUIPage(
            children: [
              ForumPageHead(
                title: AppLocalizations.of(context)!.registerTitle,
                subtitle: AppLocalizations.of(context)!.registerSubtitle,
                showNavigation: true,
              ),
              const SizedBox(height: FUITokens.gap20),
              _RegisterPanel(
                controller: controller,
                usernameController: usernameController,
                emailController: emailController,
                nicknameController: nicknameController,
                inviteCodeController: inviteCodeController,
                passwordController: passwordController,
                confirmPasswordController: confirmPasswordController,
              ),
              const SizedBox(height: FUITokens.gap16),
              _RegisterHelpPanel(siteUrl: getIt<ForumRepository>().baseUrl),
            ],
          ),
        ),
      ),
    );
  }
}

class _RegisterPanel extends StatelessWidget {
  const _RegisterPanel({
    required this.controller,
    required this.usernameController,
    required this.emailController,
    required this.nicknameController,
    required this.inviteCodeController,
    required this.passwordController,
    required this.confirmPasswordController,
  });

  final RegisterController controller;
  final TextEditingController usernameController;
  final TextEditingController emailController;
  final TextEditingController nicknameController;
  final TextEditingController inviteCodeController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = !controller.isLoading;
    return FUISurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _RegisterIconBox(icon: FUIIcons.person),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.registerPanelTitle,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: FUITokens.gap4),
                    Text(
                      l10n.registerPanelSubtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap20),
          Obx(() {
            final error = controller.errorFor('username');
            return _RegisterField(
              error: error,
              child: FUITextField(
                controller: usernameController,
                label: l10n.registerUsernameLabel,
                hintText: l10n.registerUsernameHint,
                prefixIcon: FUIIcons.person,
                enabled: enabled,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newUsername],
                onChanged: (value) => controller.username = value,
              ),
            );
          }),
          const SizedBox(height: FUITokens.gap14),
          Obx(() {
            final error = controller.errorFor('email');
            return _RegisterField(
              error: error,
              child: FUITextField(
                controller: emailController,
                label: l10n.registerEmailLabel,
                hintText: l10n.registerEmailHint,
                prefixIcon: ForumIcons.mail,
                enabled: enabled,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                onChanged: (value) => controller.email = value,
              ),
            );
          }),
          if (controller.showNickname) ...[
            const SizedBox(height: FUITokens.gap14),
            Obx(() {
              final error = controller.errorFor('nickname');
              return _RegisterField(
                error: error,
                child: FUITextField(
                  controller: nicknameController,
                  label: l10n.registerNicknameLabel,
                  hintText: l10n.registerNicknameHint,
                  prefixIcon: FUIIcons.person,
                  enabled: enabled,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.nickname],
                  onChanged: (value) => controller.nickname = value,
                ),
              );
            }),
          ],
          if (controller.showInviteCode) ...[
            const SizedBox(height: FUITokens.gap14),
            Obx(() {
              final error = controller.errorFor('inviteCode');
              final required = controller.inviteCodeRequired;
              return _RegisterField(
                error: error,
                child: FUITextField(
                  controller: inviteCodeController,
                  label: required
                      ? l10n.registerInviteCodeLabelRequired
                      : l10n.registerInviteCodeLabel,
                  hintText: l10n.registerInviteCodeHint,
                  prefixIcon: ForumIcons.invite,
                  enabled: enabled,
                  textInputAction: TextInputAction.next,
                  onChanged: (value) => controller.inviteCode = value,
                ),
              );
            }),
          ],
          const SizedBox(height: FUITokens.gap14),
          Obx(() {
            final error = controller.errorFor('password');
            return _RegisterField(
              error: error,
              child: FUITextField(
                controller: passwordController,
                label: l10n.registerPasswordLabel,
                hintText: l10n.registerPasswordHint,
                prefixIcon: FUIIcons.password,
                enabled: enabled,
                obscureText: controller.obscurePassword.value,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                onChanged: (value) => controller.password = value,
                suffix: FUIIconButton(
                  icon: controller.obscurePassword.value
                      ? FUIIcons.visibilityOff
                      : FUIIcons.visibility,
                  tooltip: controller.obscurePassword.value
                      ? l10n.loginShowPassword
                      : l10n.loginHidePassword,
                  onPressed: enabled ? controller.togglePasswordVisible : null,
                ),
              ),
            );
          }),
          const SizedBox(height: FUITokens.gap14),
          Obx(() {
            final error = controller.errorFor('confirmPassword');
            return _RegisterField(
              error: error,
              child: FUITextField(
                controller: confirmPasswordController,
                label: l10n.registerConfirmPasswordLabel,
                prefixIcon: FUIIcons.password,
                enabled: enabled,
                obscureText: controller.obscureConfirmPassword.value,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                onChanged: (value) => controller.confirmPassword = value,
                onSubmitted: (_) {
                  if (enabled) controller.startRegister(context);
                },
                suffix: FUIIconButton(
                  icon: controller.obscureConfirmPassword.value
                      ? FUIIcons.visibilityOff
                      : FUIIcons.visibility,
                  tooltip: controller.obscureConfirmPassword.value
                      ? l10n.loginShowPassword
                      : l10n.loginHidePassword,
                  onPressed: enabled
                      ? controller.toggleConfirmPasswordVisible
                      : null,
                ),
              ),
            );
          }),
          if (controller.turnstileBlocked) ...[
            const SizedBox(height: FUITokens.gap14),
            _TurnstileNotice(siteUrl: getIt<ForumRepository>().baseUrl),
          ],
          const SizedBox(height: FUITokens.gap20),
          FUIButton(
            label: l10n.registerButton,
            icon: controller.isLoading ? null : FUIIcons.person,
            loading: controller.isLoading,
            fullWidth: true,
            onPressed: enabled ? () => controller.startRegister(context) : null,
          ),
        ],
      ),
    );
  }
}

/// 字段 + 字段级错误文案。
class _RegisterField extends StatelessWidget {
  const _RegisterField({required this.child, this.error});

  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final message = error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        child,
        if (message != null && message.isNotEmpty) ...[
          const SizedBox(height: FUITokens.gap6),
          Text(
            message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.colors.danger,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

/// 论坛开启了 Turnstile 注册验证时的提示。
///
/// 当前客户端没有 WebView 渲染能力，无法完成 Cloudflare 挑战，
/// 因此引导用户到网页端完成注册。
class _TurnstileNotice extends StatelessWidget {
  const _TurnstileNotice({required this.siteUrl});

  final String siteUrl;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: context.colors.warningSoft,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        border: Border.all(color: context.colors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ForumIcons.shield,
                size: FUITokens.iconSm,
                color: context.colors.warning,
              ),
              const SizedBox(width: FUITokens.gap8),
              Expanded(
                child: Text(
                  l10n.registerTurnstileTitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.colors.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap6),
          Text(
            l10n.registerTurnstileUnsupported,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.colors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: FUITokens.gap8),
          FUIButton(
            label: l10n.registerOpenWeb,
            icon: FUIIcons.open,
            variant: FUIButtonVariant.ghost,
            small: true,
            onPressed: () => launchUrlString(siteUrl),
          ),
        ],
      ),
    );
  }
}

class _RegisterHelpPanel extends StatelessWidget {
  const _RegisterHelpPanel({required this.siteUrl});

  final String siteUrl;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FUISurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.registerHelpTitle,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: FUITokens.gap8),
          Text(
            l10n.registerHelpDescription,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.colors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: FUITokens.gap14),
          FUIButton(
            label: l10n.registerOpenWeb,
            icon: FUIIcons.open,
            variant: FUIButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => launchUrlString(siteUrl),
          ),
        ],
      ),
    );
  }
}

class _RegisterIconBox extends StatelessWidget {
  const _RegisterIconBox({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: context.colors.primarySoft,
        borderRadius: BorderRadius.circular(FUITokens.radiusSm),
      ),
      child: Icon(icon, size: FUITokens.iconMd, color: context.colors.primary),
    );
  }
}
