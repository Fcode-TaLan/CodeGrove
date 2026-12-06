import 'package:flutter/material.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/forgot_password/controller.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// 应用内「忘记密码」页：输入邮箱 → 请求重置链接。
///
/// Turnstile（`turnstileForgot`）开启时当前客户端无法完成挑战，
/// 页面会提示并引导到网页端。
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  late final String _tag;
  late final ForgotPasswordController controller;
  late final TextEditingController emailController;

  @override
  void initState() {
    super.initState();
    _tag = 'ForgotPasswordPage:${identityHashCode(this)}';
    controller = Get.put(ForgotPasswordController(), tag: _tag);
    emailController = TextEditingController();
  }

  @override
  void dispose() {
    emailController.dispose();
    if (Get.isRegistered<ForgotPasswordController>(tag: _tag)) {
      Get.delete<ForgotPasswordController>(tag: _tag);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return GetBuilder<ForgotPasswordController>(
      tag: _tag,
      id: 'forgot_password_form',
      builder: (controller) => PopScope(
        canPop: !controller.isLoading,
        child: Scaffold(
          backgroundColor: context.colors.background,
          body: FUIPage(
            children: [
              ForumPageHead(
                title: l10n.forgotPasswordTitle,
                subtitle: l10n.forgotPasswordSubtitle,
                showNavigation: true,
              ),
              const SizedBox(height: FUITokens.gap20),
              if (controller.sent)
                _ForgotPasswordSentPanel(
                  email: controller.email.trim(),
                  onRetry: controller.reset,
                )
              else
                _ForgotPasswordPanel(
                  controller: controller,
                  emailController: emailController,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ForgotPasswordPanel extends StatelessWidget {
  const _ForgotPasswordPanel({
    required this.controller,
    required this.emailController,
  });

  final ForgotPasswordController controller;
  final TextEditingController emailController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = !controller.isLoading;
    final siteUrl = getIt<ForumRepository>().baseUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FUISurface(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _ForgotPasswordIconBox(icon: ForumIcons.mail),
                  const SizedBox(width: FUITokens.gap10),
                  Expanded(
                    child: Text(
                      l10n.forgotPasswordTitle,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FUITokens.gap20),
              Obx(() {
                final error = controller.errorFor('email');
                return _ForgotPasswordField(
                  error: error,
                  child: FUITextField(
                    controller: emailController,
                    label: l10n.forgotPasswordEmailLabel,
                    hintText: l10n.forgotPasswordEmailHint,
                    prefixIcon: ForumIcons.mail,
                    enabled: enabled,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.email],
                    onChanged: (value) => controller.email = value,
                    onSubmitted: (_) {
                      if (enabled) controller.submit(context);
                    },
                  ),
                );
              }),
              if (controller.turnstileBlocked) ...[
                const SizedBox(height: FUITokens.gap14),
                _ForgotPasswordTurnstileNotice(siteUrl: siteUrl),
              ],
              const SizedBox(height: FUITokens.gap20),
              FUIButton(
                label: l10n.forgotPasswordButton,
                icon: controller.isLoading ? null : ForumIcons.mail,
                loading: controller.isLoading,
                fullWidth: true,
                onPressed: enabled ? () => controller.submit(context) : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: FUITokens.gap12),
        Center(
          child: FUIButton(
            label: l10n.forgotPasswordBackToLogin,
            icon: FUIIcons.login,
            variant: FUIButtonVariant.ghost,
            small: true,
            onPressed: enabled ? () => Navigator.of(context).maybePop() : null,
          ),
        ),
      ],
    );
  }
}

/// 提交成功后的「请查收邮件」态。
class _ForgotPasswordSentPanel extends StatelessWidget {
  const _ForgotPasswordSentPanel({required this.email, required this.onRetry});

  final String email;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FUISurface(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: context.colors.successSoft,
                  borderRadius: BorderRadius.circular(FUITokens.radiusSm),
                ),
                child: Icon(
                  FUIIcons.checkmark,
                  size: FUITokens.iconMd,
                  color: context.colors.success,
                ),
              ),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: Text(
                  l10n.forgotPasswordSentTitle,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap14),
          Text(
            l10n.forgotPasswordSentBody,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: context.colors.textSecondary,
              height: 1.45,
            ),
          ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: FUITokens.gap10),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: FUITokens.gap12,
                vertical: FUITokens.gap8,
              ),
              decoration: BoxDecoration(
                color: context.colors.primarySoft,
                borderRadius: BorderRadius.circular(FUITokens.radiusSm),
              ),
              child: Row(
                children: [
                  Icon(
                    ForumIcons.mail,
                    size: FUITokens.iconSm,
                    color: context.colors.primary,
                  ),
                  const SizedBox(width: FUITokens.gap8),
                  Expanded(
                    child: Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: context.colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: FUITokens.gap20),
          FUIButton(
            label: l10n.forgotPasswordBackToLogin,
            icon: FUIIcons.login,
            fullWidth: true,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(height: FUITokens.gap8),
          Center(
            child: FUIButton(
              label: l10n.commonActionRefresh,
              icon: FUIIcons.open,
              variant: FUIButtonVariant.ghost,
              small: true,
              onPressed: onRetry,
            ),
          ),
        ],
      ),
    );
  }
}

/// 字段 + 字段级错误文案。
class _ForgotPasswordField extends StatelessWidget {
  const _ForgotPasswordField({required this.child, this.error});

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

/// 论坛开启了 Turnstile 忘记密码验证时的提示。
class _ForgotPasswordTurnstileNotice extends StatelessWidget {
  const _ForgotPasswordTurnstileNotice({required this.siteUrl});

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
            l10n.forgotPasswordTurnstileUnsupported,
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

class _ForgotPasswordIconBox extends StatelessWidget {
  const _ForgotPasswordIconBox({required this.icon});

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
