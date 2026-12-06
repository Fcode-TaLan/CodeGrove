/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: F_code 3821743563@qq.com
 * Copyright (c) 2026 by cubevlmu. Original work.
 * Copyright (c) 2026 by F_code. Modified work.
 * 
 * This file is part of the CodeGrove Mobile App.
 * Licensed under the GNU General Public License v2.0 (GPL-2.0).
 */

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:codegrove/app/local_controller.dart';
import 'package:codegrove/data/migration/local_data_migration.dart';
import 'package:codegrove/data/perf/runtime_perf_monitor.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/codegrove_app.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/storage_utils.dart';
import 'package:codegrove/utils/window_util.dart';
import 'package:window_manager/window_manager.dart';

final kIsDesktopPlatform =
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalDataMigration.runBeforeBootstrap();
  final bootstrapTasks = <Future<void>>[
    StorageUtils.ensureInitialized(),
    LogUtil.init(),
  ];
  if (kIsDesktopPlatform) {
    bootstrapTasks.add(windowManager.ensureInitialized());
  }
  await Future.wait(bootstrapTasks);

  WindowResizeObserver.instance.init();
  setupInjector();
  Get.put(LocaleController(), permanent: true);
  runApp(const CodeGroveApp());
  RuntimePerfMonitor.start();
  unawaited(_configureSystemUi());
}

Future<void> _configureSystemUi() async {
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final isMobilePlatform =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (isMobilePlatform) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarColor: Colors.transparent,
    ),
  );
}
