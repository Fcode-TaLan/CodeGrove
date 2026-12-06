import 'package:flutter/material.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/settings/dev_page.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/utils/app_info.dart';
import 'package:url_launcher/url_launcher_string.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  // Upstream project (original author)
  static const upstreamAuthorUrl = 'https://github.com/cubevlmu';
  static const upstreamProjectUrl = 'https://github.com/cubevlmu/StarForum';
  // CodeGrove maintainer links
  static const websiteUrl = 'https://codegrove.vip';
  static const homepageUrl = 'https://fcode.pages.dev';
  static const bilibiliUrl = 'https://space.bilibili.com/3546722598914878';
  static int tapTimes = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: context.colors.background,
      body: FUIPage(
        children: [
          ForumPageHead(title: l10n.aboutTitle, subtitle: l10n.aboutSubtitle),
          const SizedBox(height: FUITokens.gap16),
          FUISurface(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Image.asset(
                  'assets/images/icon.png',
                  width: 72,
                  height: 72,
                  cacheWidth: 144,
                  cacheHeight: 144,
                ),
                const SizedBox(height: FUITokens.gap12),
                Text(
                  'CodeGrove',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: FUITokens.gap4),
                GestureDetector(
                  onTap: _handleVersionTap,
                  child: FutureBuilder<String>(
                    future: AppInfo.versionLabel(),
                    builder: (context, snapshot) {
                      final version = snapshot.data ?? '';
                      return Text(
                        version.isEmpty
                            ? l10n.aboutVersion
                            : '${l10n.aboutVersion} $version',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.colors.textTertiary,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: FUITokens.gap12),
                Text(
                  l10n.aboutDescription,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.colors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: FUITokens.gap16),
          FUISection(
            title: l10n.aboutFeaturesSection,
            children: [
              FUITile(
                icon: ForumIcons.cache,
                title: l10n.aboutFeatureSyncTitle,
                subtitle: l10n.aboutFeatureSyncDescription,
                showChevron: false,
              ),
              FUITile(
                icon: FUIIcons.palette,
                title: l10n.aboutFeatureInterfaceTitle,
                subtitle: l10n.aboutFeatureInterfaceDescription,
                showChevron: false,
              ),
              FUITile(
                icon: ForumIcons.forum,
                title: l10n.aboutFeatureCommunityTitle,
                subtitle: l10n.aboutFeatureCommunityDescription,
                showChevron: false,
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap16),
          FUISection(
            title: l10n.aboutProjectSection,
            children: [
              FUITile(
                icon: ForumIcons.globe,
                title: l10n.aboutWebsite,
                subtitle: websiteUrl,
                onTap: () => launchUrlString(websiteUrl),
              ),
              FUITile(
                icon: FUIIcons.person,
                title: l10n.aboutMaintainer,
                subtitle: 'F_code',
                onTap: () => launchUrlString(homepageUrl),
              ),
              FUITile(
                icon: ForumIcons.video,
                title: l10n.aboutBilibili,
                subtitle: l10n.aboutBilibiliSubtitle,
                onTap: () => launchUrlString(bilibiliUrl),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap16),
          FUISection(
            title: l10n.aboutUpstreamSection,
            children: [
              FUITile(
                icon: FUIIcons.person,
                title: l10n.aboutAuthor,
                subtitle: 'cubevlmu @ flybird studio',
                onTap: () => launchUrlString(upstreamAuthorUrl),
              ),
              FUITile(
                icon: ForumIcons.github,
                title: l10n.aboutProjectLink,
                subtitle: upstreamProjectUrl,
                onTap: () => launchUrlString(upstreamProjectUrl),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap16),
          FUISection(
            title: l10n.aboutSupportSection,
            children: [
              FUITile(
                icon: FUIIcons.privacy,
                title: l10n.aboutLicense,
                subtitle: l10n.aboutLicensesSubtitle,
                onTap: () => FuiNavigation.openDetail(
                  context,
                  builder: (_) => const LicensePage(
                    applicationIcon: Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Image(
                        image: AssetImage('assets/images/icon.png'),
                        width: 96,
                        height: 96,
                      ),
                    ),
                    applicationName: 'CodeGrove',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _handleVersionTap() {
    tapTimes++;
    if (tapTimes < 6) return;
    tapTimes = 0;
    FuiNavigation.openDetail(context, builder: (_) => const DevSettingPage());
  }
}
