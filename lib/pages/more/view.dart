/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'dart:async';

import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/calendar/view.dart';
import 'package:codegrove/pages/more/controller.dart';
import 'package:codegrove/pages/points/view.dart';
import 'package:codegrove/pages/verified/view.dart';
import 'package:codegrove/utils/fa_icon_mapper.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/snackbar_utils.dart';

/// 「更多」页：扩展中心。
///
/// 聚合积分系统与各 Flarum 扩展的入口，入口是否显示由
/// [ForumExtensionFlags]（来自论坛 `/api` 根属性）决定。
///
/// 包含三块内容：
/// - 「功能」：积分系统（ramon-point-system）；
/// - 「扩展」：日历、认证说明等由扩展开关驱动的入口；
/// - 「链接」：fof-links 配置的导航链接（支持二级菜单），交给系统浏览器打开。
class MorePage extends StatefulWidget {
  const MorePage({super.key});

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage>
    with AutomaticKeepAliveClientMixin {
  late final MoreController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<MoreController>(tag: MoreController.tag)
        ? Get.find<MoreController>(tag: MoreController.tag)
        : Get.put(MoreController(), tag: MoreController.tag);
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Column(
        children: [
          Padding(
            padding: ForumLayout.pageHeadPadding,
            child: ForumPageHead(
              title: l10n.moreTitle,
              subtitle: l10n.moreSubtitle,
              showNavigation: false,
            ),
          ),
          Expanded(
            child: FUIRefresh(
              onRefresh: controller.refresh,
              refreshOnStart: false,
              loadEnabled: false,
              childBuilder: (context, physics) => Obx(() {
                final entries = controller.visibleEntries;
                final linkTree = controller.linkTree;
                return ListView(
                  physics: physics,
                  padding: const EdgeInsets.fromLTRB(
                    FUITokens.pagePadding,
                    FUITokens.gap8,
                    FUITokens.pagePadding,
                    FUITokens.gap24,
                  ),
                  children: [
                    FUISection(
                      title: l10n.moreSectionFeatures,
                      children: [
                        FUITile(
                          icon: ForumIcons.points,
                          title: l10n.pointsTitle,
                          subtitle: l10n.pointsSubtitle,
                          onTap: () => FuiNavigation.openDetail(
                            context,
                            builder: (_) => const PointsPage(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: FUITokens.gap16),
                    FUISection(
                      title: l10n.moreSectionExtensions,
                      children: [
                        if (entries.isEmpty)
                          _MoreEmptyTile(text: l10n.moreNoExtensions)
                        else
                          for (final entry in entries)
                            _buildEntryTile(context, l10n, entry),
                      ],
                    ),
                    if (linkTree.isNotEmpty) ...[
                      const SizedBox(height: FUITokens.gap16),
                      FUISection(
                        title: l10n.moreSectionLinks,
                        children: [
                          for (final node in linkTree) ...[
                            _buildLinkTile(context, node.link),
                            // 二级菜单：子链接缩进显示在父链接下方。
                            for (final child in node.children)
                              _buildLinkTile(context, child, indented: true),
                          ],
                        ],
                      ),
                    ],
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEntryTile(
    BuildContext context,
    AppLocalizations l10n,
    MoreEntry entry,
  ) {
    final (icon, title, subtitle) = switch (entry) {
      MoreEntry.calendar => (
        FUIIcons.calendar,
        l10n.moreCalendarTitle,
        l10n.moreCalendarSubtitle,
      ),
      MoreEntry.verified => (
        FluentIcons.checkmark_starburst_24_regular,
        l10n.moreVerifiedTitle,
        l10n.moreVerifiedSubtitle,
      ),
      MoreEntry.points => (
        ForumIcons.points,
        l10n.pointsTitle,
        l10n.pointsSubtitle,
      ),
    };

    return FUITile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: () => _openEntry(context, entry),
    );
  }

  void _openEntry(BuildContext context, MoreEntry entry) {
    final Widget page = switch (entry) {
      MoreEntry.calendar => const CalendarPage(),
      MoreEntry.verified => const VerifiedInfoPage(),
      MoreEntry.points => const PointsPage(),
    };
    FuiNavigation.openDetail(context, builder: (_) => page);
  }

  /// 渲染单个 fof-links 链接。
  ///
  /// 纯分组标题（无地址）不可点击、不显示箭头；普通链接显示外链图标。
  Widget _buildLinkTile(
    BuildContext context,
    ForumLink link, {
    bool indented = false,
  }) {
    final title = link.title.trim().isEmpty ? link.url : link.title.trim();
    final tile = FUITile(
      leading: _LinkIcon(icon: link.icon, isGroup: link.isGroup),
      title: title,
      subtitle: link.isGroup ? null : _linkSubtitle(link),
      showChevron: !link.isGroup,
      onTap: link.isGroup ? null : () => _openLink(context, link),
    );
    if (!indented) return tile;
    return Padding(
      padding: const EdgeInsets.only(left: FUITokens.gap16),
      child: tile,
    );
  }

  String? _linkSubtitle(ForumLink link) {
    final uri = Uri.tryParse(link.url.trim());
    if (uri == null) return null;
    if (!uri.hasScheme && !uri.hasAuthority) return null;
    final host = uri.host;
    return host.isEmpty ? null : host;
  }

  /// 打开链接：统一交给系统浏览器。
  ///
  /// fof-pages 的站内页面阅读器已移除，指向 `/p/<slug>` 的链接
  /// 同样在浏览器中打开。
  Future<void> _openLink(BuildContext context, ForumLink link) async {
    final l10n = AppLocalizations.of(context)!;
    await _launchExternal(context, link.url, l10n.moreLinkOpenFailed);
  }

  static Future<void> _launchExternal(
    BuildContext context,
    String url,
    String failureMessage,
  ) async {
    final uri = _withScheme(url.trim());
    if (uri == null) {
      SnackbarUtils.showError(msg: failureMessage);
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) SnackbarUtils.showError(msg: failureMessage);
    } catch (e) {
      LogUtil.warn('[More] launch link failed: $e');
      if (context.mounted) SnackbarUtils.showError(msg: failureMessage);
    }
  }

  /// 补全协议：站长可能填写 `example.com/page` 这种无协议地址。
  static Uri? _withScheme(String raw) {
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    if (uri.hasScheme) return uri;
    return Uri.tryParse('https://$raw');
  }
}

/// fof-links 链接的图标。
///
/// 服务端给的是 FontAwesome 类名（如 `fas fa-star`），客户端无法直接渲染，
/// 这里按类名中的关键词映射到语义相近的 Fluent 图标，未命中时用通用图标。
class _LinkIcon extends StatelessWidget {
  const _LinkIcon({required this.icon, required this.isGroup});

  final String icon;
  final bool isGroup;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: colors.surfacePressed,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      ),
      child: Icon(
        _resolveIcon(icon, isGroup),
        size: FUITokens.iconMd,
        color: colors.textSecondary,
      ),
    );
  }

  static IconData _resolveIcon(String icon, bool isGroup) {
    // 统一走 FontAwesome → Fluent 映射表；分组标题没有图标时用文件夹。
    final fallback = isGroup
        ? FluentIcons.folder_24_regular
        : FluentIcons.link_24_regular;
    return FaIconMapper.resolveOr(icon, fallback: fallback);
  }
}

/// 没有任何可用扩展时的占位行。
class _MoreEmptyTile extends StatelessWidget {
  const _MoreEmptyTile({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return FUITile(
      leading: Icon(
        FUIIcons.info,
        size: FUITokens.iconMd,
        color: context.colors.textTertiary,
      ),
      title: text,
      showChevron: false,
    );
  }
}
