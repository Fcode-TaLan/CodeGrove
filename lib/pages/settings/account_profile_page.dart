/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/repository/user_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/user/controllers/user_profile_controller.dart';
import 'package:codegrove/utils/shared_dialog.dart' as shared;
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/utils/string_util.dart';
import 'package:codegrove/widgets/avatar_crop_dialog.dart';
import 'package:codegrove/widgets/shared_notice.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';

/// 「账户信息」页：集中管理当前登录账号的头像、昵称、签名。
///
/// 入口位于设置页「账号」分区（原本这些编辑入口散落在「我的」页
/// 资料头部的铅笔图标上，按用户要求统一收进设置）。
///
/// 复用「我的」页已加载的 [UserProfileController]（tag `user_space:<id>`），
/// 这样在这里修改后回到「我的」页会立即生效；若该控制器不存在
/// （例如从深链直接进入），则新建一个并加载。
class AccountProfilePage extends StatefulWidget {
  const AccountProfilePage({super.key});

  @override
  State<AccountProfilePage> createState() => _AccountProfilePageState();
}

class _AccountProfilePageState extends State<AccountProfilePage> {
  late final UserProfileController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    final repo = getIt<UserRepo>();
    final userId = repo.userId;
    final tag = 'user_space:$userId';
    if (Get.isRegistered<UserProfileController>(tag: tag)) {
      _controller = Get.find<UserProfileController>(tag: tag);
      _ownsController = false;
    } else {
      _controller = Get.put(UserProfileController(userId: userId), tag: tag);
      _ownsController = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.load();
    });
  }

  @override
  void dispose() {
    // 复用「我的」页的控制器时不在此销毁，由 UserPageController 负责生命周期。
    if (_ownsController &&
        Get.isRegistered<UserProfileController>(tag: _tag)) {
      Get.delete<UserProfileController>(tag: _tag);
    }
    super.dispose();
  }

  String get _tag => 'user_space:${_controller.userId}';

  // ─────────────────────────── 交互 ───────────────────────────

  Future<void> _editNickname(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final textController = TextEditingController(
      text: _controller.info?.displayName ?? '',
    );
    final confirmed = await shared.SharedDialog.showContentDialog(
      context,
      title: l10n.userNicknameEditTitle,
      content: _NicknameEditContent(controller: textController),
      cancelText: l10n.commonActionCancel,
      confirmText: l10n.commonActionConfirm,
      icon: FUIIcons.person,
    );
    final nickname = confirmed ? textController.text.trim() : null;
    textController.dispose();
    if (nickname == null || nickname.isEmpty || !context.mounted) return;
    final ok = await _controller.updateNicknameText(nickname);
    if (!context.mounted) return;
    if (ok) {
      SnackbarUtils.showSuccess(msg: l10n.userNicknameUpdateSuccess);
    } else {
      SnackbarUtils.showError(msg: l10n.userNicknameUpdateFailed);
    }
  }

  Future<void> _editBio(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final bioController = TextEditingController(
      text: _controller.info?.bio ?? '',
    );
    final confirmed = await shared.SharedDialog.showContentDialog(
      context,
      title: l10n.userBioEditTitle,
      content: _BioEditContent(
        controller: bioController,
        maxLength: _controller.bioMaxLength,
      ),
      cancelText: l10n.commonActionCancel,
      confirmText: l10n.commonActionConfirm,
      icon: FUIIcons.person,
    );
    final bio = confirmed ? bioController.text.trim() : null;
    bioController.dispose();
    if (bio == null || !context.mounted) return;
    final ok = await _controller.updateBioText(bio);
    if (!context.mounted) return;
    if (ok) {
      SnackbarUtils.showSuccess(msg: l10n.userBioUpdateSuccess);
    } else {
      SnackbarUtils.showError(msg: l10n.userBioUpdateFailed);
    }
  }

  /// 邮箱行的副标题：地址 + 确认状态。
  String _emailSubtitle(AppLocalizations l10n, UserInfo info) {
    final email = info.email.trim();
    if (email.isEmpty) return l10n.accountProfileNotSet;
    if (info.isEmailConfirmed) return email;
    return '$email · ${l10n.accountProfileEmailUnconfirmed}';
  }

  /// 修改邮箱：弹出输入框 → 提交 → 提示查收确认邮件。
  ///
  /// Flarum 不会立刻改写邮箱，而是向新地址发送确认邮件，用户点击
  /// 邮件中的链接后才完成更换；在此之前 `isEmailConfirmed` 为 false。
  Future<void> _editEmail(BuildContext context, UserInfo info) async {
    final l10n = AppLocalizations.of(context)!;
    final emailController = TextEditingController();
    final confirmed = await shared.SharedDialog.showContentDialog(
      context,
      title: l10n.accountProfileEmailEditTitle,
      content: _EmailEditContent(
        controller: emailController,
        current: info.email.trim(),
      ),
      cancelText: l10n.commonActionCancel,
      confirmText: l10n.accountProfileEmailEditConfirm,
      icon: ForumIcons.mail,
    );
    final email = confirmed ? emailController.text.trim() : null;
    emailController.dispose();
    if (email == null || email.isEmpty || !context.mounted) return;
    if (!_isValidEmail(email)) {
      SnackbarUtils.showError(msg: l10n.accountProfileEmailInvalid);
      return;
    }
    if (email == info.email.trim()) {
      SnackbarUtils.showSuccess(msg: l10n.accountProfileEmailUnchanged);
      return;
    }
    final error = await _controller.updateEmailText(email);
    if (!context.mounted) return;
    if (error == null) {
      await shared.SharedDialog.showConfirmDialog(
        context,
        title: l10n.accountProfileEmailSentTitle,
        content: l10n.accountProfileEmailSentBody(email),
        confirmText: l10n.commonActionConfirm,
        icon: ForumIcons.mailFilled,
      );
      return;
    }
    SnackbarUtils.showError(msg: _emailErrorText(l10n, error));
  }

  static bool _isValidEmail(String value) {
    // 与 Flarum 服务端校验保持一致：仅需形如 `a@b.c`。
    final regex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    return regex.hasMatch(value);
  }

  /// 把服务端错误映射为用户可读文案。
  ///
  /// Flarum 对邮箱的 422 校验键为 `email`，常见 detail：
  /// `The email has already been taken.` / `The email must be a valid email address.`
  static String _emailErrorText(AppLocalizations l10n, RepoError error) {
    final detail = (error.validationErrors['email'] ?? error.detail ?? '')
        .toLowerCase();
    if (detail.contains('already been taken') ||
        detail.contains('has already been taken')) {
      return l10n.accountProfileEmailTaken;
    }
    if (detail.contains('valid email')) {
      return l10n.accountProfileEmailInvalid;
    }
    return switch (error.type) {
      RepoErrorType.network || RepoErrorType.timeout =>
        l10n.accountProfileEmailNetworkError,
      RepoErrorType.forbidden => l10n.accountProfileEmailForbidden,
      _ => l10n.accountProfileEmailUpdateFailed,
    };
  }

  // ─────────────────────────── 视图 ───────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.background,
      body: FUIPage(
        children: [
          ForumPageHead(
            title: l10n.accountProfileTitle,
            subtitle: l10n.accountProfileSubtitle,
          ),
          const SizedBox(height: FUITokens.gap16),
          Obx(() {
            final info = _controller.info;
            if (info == null) {
              if (_controller.isProfileLoading.value) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return NoticeWidget(
                emoji: '🤦‍♂️',
                title: l10n.userInvalidAccountTitle,
                tips: l10n.userInvalidAccountTips,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _AvatarCard(
                  controller: _controller,
                  info: info,
                ),
                const SizedBox(height: FUITokens.gap16),
                FUISection(
                  title: l10n.accountProfileBasicSection,
                  children: [
                    FUITile(
                      icon: FUIIcons.person,
                      title: l10n.userNicknameEditTitle,
                      subtitle: info.displayName.isEmpty
                          ? l10n.accountProfileNotSet
                          : info.displayName,
                      enabled: _controller.canEditNickname,
                      onTap: () => _editNickname(context),
                    ),
                    FUITile(
                      icon: ForumIcons.edit,
                      title: l10n.userBioEditTitle,
                      subtitle: info.bio.trim().isEmpty
                          ? l10n.accountProfileNotSet
                          : info.bio.trim(),
                      enabled: _controller.canEditBio,
                      onTap: () => _editBio(context),
                    ),
                    FUITile(
                      icon: ForumIcons.mail,
                      title: l10n.userFieldEmail,
                      subtitle: _emailSubtitle(l10n, info),
                      enabled: _controller.isMe(),
                      onTap: () => _editEmail(context, info),
                    ),
                  ],
                ),
                const SizedBox(height: FUITokens.gap16),
                FUISection(
                  title: l10n.accountProfileReadonlySection,
                  children: [
                    FUITile(
                      icon: FUIIcons.person,
                      title: l10n.userFieldUsername,
                      subtitle: info.username,
                      showChevron: false,
                    ),
                    FUITile(
                      icon: FUIIcons.calendar,
                      title: l10n.userFieldJoinedAt,
                      subtitle: _controller.getRegisterAt(),
                      showChevron: false,
                    ),
                  ],
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

/// 头像卡片：大头像 + 「更换头像」按钮（复用「我的」页的裁剪上传流程）。
class _AvatarCard extends StatelessWidget {
  const _AvatarCard({required this.controller, required this.info});

  final UserProfileController controller;
  final UserInfo info;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final canEdit = !controller.isAvatarLocked;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(FUITokens.gap16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          EditableAvatarButton(
            controller: controller,
            avatarUrl: info.avatarUrl,
            canEdit: canEdit,
            radius: 32,
            placeholder: StringUtil.getAvatarFirstChar(info.displayName),
            width: 64,
            height: 64,
          ),
          const SizedBox(width: FUITokens.gap16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.displayName.isEmpty ? info.username : info.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  canEdit
                      ? l10n.accountProfileAvatarHint
                      : l10n.accountProfileAvatarLocked,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NicknameEditContent extends StatelessWidget {
  const _NicknameEditContent({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      borderSide: BorderSide(color: colors.border),
    );
    return SizedBox(
      width: 420,
      child: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 1,
        maxLength: 50,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: l10n.userNicknameEditHint,
          filled: true,
          fillColor: colors.surface,
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: colors.primary, width: 1.4),
          ),
        ),
      ),
    );
  }
}

class _BioEditContent extends StatelessWidget {
  const _BioEditContent({required this.controller, this.maxLength = 0});

  final TextEditingController controller;

  /// 简介最大长度（fof-user-bio）；0 表示不限制。
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      borderSide: BorderSide(color: colors.border),
    );
    return SizedBox(
      width: 420,
      child: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 5,
        minLines: 4,
        maxLength: maxLength > 0 ? maxLength : 200,
        textInputAction: TextInputAction.newline,
        decoration: InputDecoration(
          hintText: l10n.userBioEditHint,
          filled: true,
          fillColor: colors.surface,
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: colors.primary, width: 1.4),
          ),
        ),
      ),
    );
  }
}

/// 修改邮箱对话框的内容：显示当前邮箱 + 新邮箱输入框。
///
/// 与昵称/简介不同，这里**不预填**旧邮箱：Flarum 会向新地址发送确认邮件，
/// 预填旧值容易让用户误以为「没改」就直接点确认。
class _EmailEditContent extends StatelessWidget {
  const _EmailEditContent({required this.controller, required this.current});

  final TextEditingController controller;

  /// 当前邮箱（可能为空），只用于提示。
  final String current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      borderSide: BorderSide(color: colors.border),
    );
    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (current.isNotEmpty) ...[
            Text(
              l10n.accountProfileEmailEditCurrent(current),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textTertiary,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: FUITokens.gap8),
          ],
          TextField(
            controller: controller,
            autofocus: true,
            maxLines: 1,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: l10n.accountProfileEmailEditHint,
              filled: true,
              fillColor: colors.surface,
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: BorderSide(color: colors.primary, width: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
