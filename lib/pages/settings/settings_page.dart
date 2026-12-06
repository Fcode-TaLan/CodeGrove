/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/session/session_state.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/digest/view.dart';
import 'package:codegrove/pages/settings/about_page.dart';
import 'package:codegrove/pages/settings/account_profile_page.dart';
import 'package:codegrove/pages/settings/dev_page.dart';
import 'package:codegrove/pages/settings/personalize_page.dart';
import 'package:codegrove/pages/settings/common_page.dart';
import 'package:codegrove/pages/settings/two_factor_page.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';

/// 设置页。
///
/// 分区顺序：账号（登录后可见）→ 应用设置 → 支持。
/// 「账号」分区承载与当前登录账号绑定的设置：
/// - 账户信息（头像 / 昵称 / 签名，原本散落在「我的」页资料头部）；
/// - 两步验证（ianm-twofactor）；
/// - 邮件摘要（ernestdefoe-digest-mail，论坛安装了该扩展时显示）。
/// 这些入口原本放在「更多」页或「我的」页，按用户要求统一收进设置。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final session = getIt<SessionState>();
    final forumRepo = getIt<ForumRepository>();
    final hasDigest =
        forumRepo.cachedForumInfo?.extensions.hasDigest ?? false;

    return Scaffold(
      backgroundColor: context.colors.background,
      body: FUIPage(
        children: [
          ForumPageHead(
            title: l10n.commonActionSettings,
            subtitle: l10n.settingsSubtitle,
          ),
          const SizedBox(height: FUITokens.gap16),
          ValueListenableBuilder<SessionSnapshot>(
            valueListenable: session.state,
            builder: (context, snapshot, _) {
              if (!snapshot.isAuthenticated) return const SizedBox.shrink();
              return Column(
                children: [
                  FUISection(
                    title: l10n.settingsAccountSection,
                    children: [
                      FUITile(
                        icon: FUIIcons.person,
                        title: l10n.accountProfileTitle,
                        subtitle: l10n.accountProfileSubtitle,
                        onTap: () => FuiNavigation.openDetail(
                          context,
                          builder: (_) => const AccountProfilePage(),
                        ),
                      ),
                      FUITile(
                        icon: ForumIcons.shield,
                        title: l10n.twoFactorTitle,
                        subtitle: l10n.twoFactorSubtitle,
                        onTap: () => FuiNavigation.openDetail(
                          context,
                          builder: (_) => const TwoFactorPage(),
                        ),
                      ),
                      if (hasDigest)
                        FUITile(
                          icon: ForumIcons.mail,
                          title: l10n.moreDigestTitle,
                          subtitle: l10n.moreDigestSubtitle,
                          onTap: () => FuiNavigation.openDetail(
                            context,
                            builder: (_) => const DigestSettingsPage(),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: FUITokens.gap16),
                ],
              );
            },
          ),
          FUISection(
            title: l10n.settingsAppSection,
            children: [
              FUITile(
                icon: FUIIcons.settings,
                title: l10n.settingsCommonTitle,
                subtitle: l10n.settingsCommonSubtitle,
                onTap: () => FuiNavigation.openDetail(
                  context,
                  builder: (_) => const CommonSettingsPage(),
                ),
              ),
              FUITile(
                icon: FUIIcons.palette,
                title: l10n.settingsPersonalizeTitle,
                subtitle: l10n.settingsAppearanceSubtitle,
                onTap: () => FuiNavigation.openDetail(
                  context,
                  builder: (_) => const PersonalizeSettingsPage(),
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap16),
          FUISection(
            title: l10n.settingsSupportSection,
            children: [
              FUITile(
                icon: FUIIcons.info,
                title: l10n.aboutTitle,
                subtitle: l10n.settingsAboutSubtitle,
                onTap: () => FuiNavigation.openDetail(
                  context,
                  builder: (_) => const AboutPage(),
                ),
              ),
              if (kDebugMode)
                FUITile(
                  icon: FUIIcons.bug,
                  title: l10n.devMenuTitle,
                  subtitle: l10n.settingsDeveloperSubtitle,
                  onTap: () => FuiNavigation.openDetail(
                    context,
                    builder: (_) => const DevSettingPage(),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
