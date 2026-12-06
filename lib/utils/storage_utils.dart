/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */

import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

class StorageUtils {
  static late final Box user;
  static late final Box networkData;
  static late final Box settings;
  static late final Box history;
  static bool _initialized = false;
  static Future<void> ensureInitialized() async {
    if (!_initialized) {
      Hive.init("${(await getApplicationSupportDirectory()).path}/hive");
      final boxes = await Future.wait<Box<dynamic>>([
        Hive.openBox("user"),
        Hive.openBox("networkData"),
        Hive.openBox("settings"),
        Hive.openBox("history"),
      ]);
      user = boxes[0];
      networkData = boxes[1];
      settings = boxes[2];
      history = boxes[3];
      _initialized = true;
    }
  }
}

class UserStorageKeys {
  static const String userFace = "userFace";
  static const String hasLogin = "hasLogin";
  static const String userName = "userName";
}

class SettingsStorageKeys {
  static const String themeMode = "themeMode";
  static const String appTheme = "appTheme";
  static const String appLang = "appLang";

  static const String autoCheckUpdate = "autoCheckUpdate";
  static const String showSearchHistory = "showSearchHistory";

  static const String textScaleFactor = 'textScaleFactor';
  static const String buttonGroupIconOnly = 'buttonGroupIconOnly';
  static const String buttonGroupAlignment = 'buttonGroupAlignment';
  static const String showDiscussionExcerpt = 'showDiscussionExcerpt';
  static const String keepStickyDiscussionsOnTop = 'keepStickyDiscussionsOnTop';
  static const String apiBaseUrl = 'apiBaseUrl';
  static const String forumInfoCache = 'forumInfoCache';
  /// 是否让应用跟随系统 / 环境变量代理。默认关闭：Windows 上通过 HTTP 代理
  /// 建立 HTTPS CONNECT 隧道时 Dart HttpClient 可能无限期挂起（connectTimeout
  /// 不覆盖隧道握手阶段），导致首页一直停在「正在同步主题列表」。
  static const String useSystemProxy = 'useSystemProxy';
}
