/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'dart:async';

import 'package:get/get.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/session/session_state.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/utils/log_util.dart';

/// 「更多」页的入口定义。
///
/// 每个入口对应一个扩展或内置功能，是否显示由 [ForumExtensionFlags] 决定。
enum MoreEntry {
  /// 积分系统（ramon-point-system）。
  points,

  /// 日历活动（ernestdefoe-calendar）。
  calendar,

  /// 认证说明（ramon-verified）。
  verified,
}

/// 邮件摘要设置（ernestdefoe-digest-mail）不在「更多」页展示，
/// 已迁入「我的」→ 设置 →「账号」分区（见 `SettingsPage`）。

class MoreController extends GetxController {
  static const String tag = 'home_more';

  final ForumRepository _forumRepo = getIt<ForumRepository>();
  final SessionState _session = getIt<SessionState>();

  /// 当前论坛的扩展开关；论坛信息尚未加载时为默认值（全部关闭）。
  final Rx<ForumExtensionFlags> extensions = const ForumExtensionFlags().obs;

  final RxBool isLoading = false.obs;

  bool get isLoggedIn => _session.current.isAuthenticated;

  ForumExtensionFlags get flags => extensions.value;

  @override
  void onInit() {
    super.onInit();
    _session.state.addListener(_onSessionChanged);
    _readFromCache();
    // 缓存中没有论坛信息（首次启动）时主动拉取一次。
    unawaited(refresh());
  }

  @override
  void onClose() {
    _session.state.removeListener(_onSessionChanged);
    super.onClose();
  }

  void _onSessionChanged() {
    // 登录态变化会影响 canCreateCalendarEvent 等权限字段。
    unawaited(refresh());
  }

  void _readFromCache() {
    final cached = _forumRepo.cachedForumInfo;
    if (cached != null) {
      extensions.value = cached.extensions;
    }
  }

  /// 从服务器刷新论坛信息（含扩展开关）。
  @override
  Future<void> refresh() async {
    if (isLoading.value || isClosed) return;
    isLoading.value = true;
    try {
      final result = await _forumRepo.refreshEnvironment(force: true);
      final info = result.data;
      if (isClosed) return;
      if (result.isSuccess && info != null) {
        extensions.value = info.extensions;
      }
    } catch (e) {
      // 刷新失败时保留缓存值；页面仍可显示已有入口。
      LogUtil.info('[More] refresh forum extensions failed: $e');
    } finally {
      if (!isClosed) isLoading.value = false;
    }
  }

  // ─────────────────────────── 入口可见性 ───────────────────────────

  /// 日历入口：扩展启用且未在服务端隐藏导航链接。
  bool get calendarVisible =>
      flags.calendarEnabled && !flags.calendarHideNavLink;

  /// 认证说明入口：存在认证档位时显示。
  bool get verifiedVisible => flags.hasVerifiedTiers;

  /// fof-links 导航链接的树形结构（顶级 + 子级，均按 position 排序）。
  List<ForumLinkNode> get linkTree => flags.linkTree;

  /// 当前可见的扩展入口（按显示顺序，不含积分）。
  ///
  /// 邮件摘要（ernestdefoe-digest-mail）不在「更多」页展示，
  /// 已迁入「我的」→ 设置 →「账号」分区。
  List<MoreEntry> get visibleEntries => [
    if (calendarVisible) MoreEntry.calendar,
    if (verifiedVisible) MoreEntry.verified,
  ];
}
