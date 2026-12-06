/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:codegrove/data/api/forum_http_transport.dart';

// ============================================================================
// TODO(CodeGrove): 更新检查功能暂时禁用。
//
// 原因：CodeGrove 尚未建立自己的 GitHub 仓库 / 发布渠道，原作者仓库
// (cubevlmu/StarForum) 的 Releases 与本 fork 的版本号不一致，直接使用会导致
// 错误的更新提示。
//
// 待仓库建立后，请执行以下步骤重新启用：
//   1. 将下方 [kUpdateCheckEnabled] 改为 true；
//   2. 将 [kGithubUpdateOwner] / [kGithubUpdateRepo] 改为 CodeGrove 自己的
//      GitHub 仓库 owner / repo；
//   3. 恢复 lib/pages/settings/common_page.dart 中被隐藏的
//      "自动检查更新" 开关与 "检查更新" 按钮（搜索 kUpdateCheckEnabled）。
// ============================================================================
const bool kUpdateCheckEnabled = false;

const String kGithubUpdateOwner = 'cubevlmu';
const String kGithubUpdateRepo = 'CodeGrove';
const String kGithubLatestReleaseUrl =
    'https://github.com/$kGithubUpdateOwner/$kGithubUpdateRepo/releases/latest';

String _normalizeVersion(String input) {
  final trimmed = input.trim();
  if (trimmed.startsWith('v') || trimmed.startsWith('V')) {
    return trimmed.substring(1);
  }
  return trimmed;
}

List<int> _parseVersionParts(String version) {
  final normalized = _normalizeVersion(version);
  final match = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:[-+].*)?$',
  ).firstMatch(normalized);
  if (match == null) {
    return const <int>[];
  }
  return [
    for (var index = 1; index <= 3; index++)
      int.tryParse(match.group(index) ?? '') ?? 0,
  ];
}

@immutable
class GithubReleaseInfo {
  const GithubReleaseInfo({
    required this.title,
    required this.description,
    required this.version,
  });

  final String title;
  final String description;
  final String version;

  factory GithubReleaseInfo.fromMap(Map<String, dynamic> json) {
    return GithubReleaseInfo(
      title: (json['name'] ?? '').toString().trim(),
      description: (json['body'] ?? '').toString(),
      version: _normalizeVersion((json['tag_name'] ?? '').toString()),
    );
  }
}

@immutable
class UpdateCheckResult {
  const UpdateCheckResult({required this.release, required this.hasUpdate});

  final GithubReleaseInfo release;
  final bool hasUpdate;
}

class UpdateHelper {
  static final Dio _http = ForumHttpTransport.create();

  static Future<GithubReleaseInfo?> fetchLatestGithubRelease({
    required String owner,
    required String repo,
  }) async {
    final response = await _http.get<Object?>(
      'https://api.github.com/repos/$owner/$repo/releases/latest',
      options: Options(
        headers: {
          'Authorization': null,
          'Accept': 'application/vnd.github+json',
        },
      ),
    );

    final data = response.data;
    if (data is! Map) {
      return null;
    }

    final mapped = Map<String, dynamic>.from(data);
    final info = GithubReleaseInfo.fromMap(mapped);
    if (info.version.isEmpty) {
      return null;
    }
    return info;
  }

  static Future<bool> isNewerThanAppVersion({
    required GithubReleaseInfo release,
    required String appVersion,
  }) async {
    final releaseParts = _parseVersionParts(release.version);
    final appParts = _parseVersionParts(_normalizeVersion(appVersion));
    final maxLength = releaseParts.length > appParts.length
        ? releaseParts.length
        : appParts.length;

    for (var i = 0; i < maxLength; i++) {
      final releaseValue = i < releaseParts.length ? releaseParts[i] : 0;
      final appValue = i < appParts.length ? appParts[i] : 0;
      if (releaseValue > appValue) {
        return true;
      }
      if (releaseValue < appValue) {
        return false;
      }
    }

    return false;
  }

  static Future<UpdateCheckResult?> checkGithubUpdate({
    required String owner,
    required String repo,
    required String appVersion,
  }) async {
    final release = await fetchLatestGithubRelease(owner: owner, repo: repo);
    if (release == null) {
      return null;
    }

    final hasUpdate = await isNewerThanAppVersion(
      release: release,
      appVersion: appVersion,
    );
    return UpdateCheckResult(release: release, hasUpdate: hasUpdate);
  }
}
