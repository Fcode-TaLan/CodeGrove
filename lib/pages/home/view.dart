/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/badge/controller.dart';
import 'package:codegrove/pages/badge/view.dart';
import 'package:codegrove/pages/home/controller.dart';
import 'package:codegrove/pages/main/controller.dart';
import 'package:codegrove/pages/post_list/controller.dart';
import 'package:codegrove/pages/post_list/view.dart';
import 'package:codegrove/pages/search/view.dart';
import 'package:codegrove/pages/subscription/controller.dart';
import 'package:codegrove/pages/subscription/view.dart';
import 'package:codegrove/pages/user_group/controller.dart';
import 'package:codegrove/pages/user_group/view.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/utils/setting_util.dart';
import 'package:codegrove/utils/html_utils.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late final HomeController controller;
  late final TabController _tabController;

  static const _tabs = 4;

  @override
  void initState() {
    controller = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>()
        : Get.put(HomeController());
    _tabController = TabController(length: _tabs, vsync: this);
    super.initState();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: colors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: ForumLayout.pageHeadPadding,
            child: _HomeHeader(
              controller: controller,
              tabController: _tabController,
            ),
          ),
          _HomeButtonGroup(
            controller: _tabController,
            items: [
              FUIButtonGroupTabItem(
                icon: ForumIcons.forum,
                label: l10n.homeSectionAllTopics,
              ),
              FUIButtonGroupTabItem(
                icon: ForumIcons.bookmark,
                label: l10n.homeSectionFollowing,
              ),
              FUIButtonGroupTabItem(
                icon: ForumIcons.people,
                label: l10n.homeSectionUsers,
              ),
              FUIButtonGroupTabItem(
                icon: ForumIcons.badge,
                label: l10n.homeSectionBadges,
              ),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(),
              children: const [
                PostListPage(),
                SubscriptionPage(),
                UserGroupPage(),
                BadgePage(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeButtonGroup extends StatelessWidget {
  const _HomeButtonGroup({required this.controller, required this.items});

  final TabController controller;
  final List<FUIButtonGroupTabItem> items;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => FUIButtonGroupTabBar(
        items: items,
        selectedIndex: controller.index,
        onSelected: controller.animateTo,
        showLabels: !SettingsUtil.buttonGroupIconOnly,
        alignment: SettingsUtil.buttonGroupAlignment.alignment,
        padding: const EdgeInsets.symmetric(horizontal: ForumLayout.edge),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.controller, required this.tabController});

  final HomeController controller;
  final TabController tabController;

  /// 桌面端（Windows / macOS / Linux）没有下拉刷新手势，在页头放一个
  /// 圆形刷新按钮刷新当前 tab；移动端保留空白。
  static bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => ForumPageHead(
        showNavigation: false,
        title: controller.info.value?.title ?? 'CodeGrove',
        subtitle: (controller.info.value?.description ?? '').isEmpty
            ? null
            : htmlToPlainText(controller.info.value?.description ?? ''),
        actions: [
          FUIIconButton(
            icon: FUIIcons.search,
            variant: FUIIconButtonVariant.ghost,
            onPressed: () {
              if (Get.isRegistered<MainController>()) {
                Get.find<MainController>().openHomeSearch();
                return;
              }
              Navigator.of(
                context,
              ).push(FuiPageRoute<void>(builder: (_) => const SearchPage()));
            },
          ),
          if (_isDesktop) ...[
            const SizedBox(width: FUITokens.gap8),
            FUIIconButton(
              icon: FUIIcons.refresh,
              variant: FUIIconButtonVariant.ghost,
              tooltip: AppLocalizations.of(context)!.commonRefresh,
              onPressed: _refreshCurrentTab,
            ),
          ],
        ],
      ),
    );
  }

  /// 触发当前 tab 的下拉刷新（走各 tab 自己的 [EasyRefreshController]，
  /// 会显示刷新动画并执行各自的 onRefresh）。
  void _refreshCurrentTab() {
    EasyRefreshController? refresh;
    switch (tabController.index) {
      case 0:
        if (Get.isRegistered<PostListController>()) {
          refresh = Get.find<PostListController>().refreshController;
        }
      case 1:
        if (Get.isRegistered<SubscriptionController>(
          tag: SubscriptionPage.tag,
        )) {
          refresh = Get.find<SubscriptionController>(
            tag: SubscriptionPage.tag,
          ).refreshController;
        }
      case 2:
        if (Get.isRegistered<UserGroupController>(tag: UserGroupPage.tag)) {
          refresh = Get.find<UserGroupController>(
            tag: UserGroupPage.tag,
          ).refreshController;
        }
      case 3:
        if (Get.isRegistered<BadgeController>(tag: BadgePage.tag)) {
          refresh = Get.find<BadgeController>(tag: BadgePage.tag).refreshController;
        }
    }
    refresh?.callRefresh();
  }
}
