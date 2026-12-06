/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */

import 'package:flutter/widgets.dart';

import 'forum_extensions.dart';

@immutable
class ForumInfo {
  final String url;
  final String title;
  final String description;
  final String welcomeTitle;
  final String welcomeMessage;
  final String logoUrl;
  final bool canUpload;

  /// 当前用户是否可以使用用户搜索（Flarum 核心 `canSearchUsers`，
  /// 默认仅管理员/有权限的组为 true；未登录恒为 false）。
  final bool canSearchUsers;

  /// 各扩展的开关与配置（认证档位、Turnstile、日历、页面、简介、反应等）。
  final ForumExtensionFlags extensions;

  static ForumInfo empty = ForumInfo(
    url: "",
    title: "",
    description: "",
    welcomeTitle: "",
    welcomeMessage: "",
    logoUrl: "",
    canUpload: false,
    canSearchUsers: false,
    extensions: const ForumExtensionFlags(),
  );

  const ForumInfo({
    required this.url,
    required this.title,
    required this.description,
    required this.welcomeTitle,
    required this.welcomeMessage,
    required this.logoUrl,
    required this.canUpload,
    this.canSearchUsers = false,
    this.extensions = const ForumExtensionFlags(),
  });

  ForumInfo copyWith({
    String? url,
    String? title,
    String? description,
    String? welcomeTitle,
    String? welcomeMessage,
    String? logoUrl,
    bool? canUpload,
    bool? canSearchUsers,
    ForumExtensionFlags? extensions,
  }) {
    return ForumInfo(
      url: url ?? this.url,
      title: title ?? this.title,
      description: description ?? this.description,
      welcomeTitle: welcomeTitle ?? this.welcomeTitle,
      welcomeMessage: welcomeMessage ?? this.welcomeMessage,
      logoUrl: logoUrl ?? this.logoUrl,
      canUpload: canUpload ?? this.canUpload,
      canSearchUsers: canSearchUsers ?? this.canSearchUsers,
      extensions: extensions ?? this.extensions,
    );
  }

  Map<String, Object?> toCacheMap() => {
    'url': url,
    'title': title,
    'description': description,
    'welcomeTitle': welcomeTitle,
    'welcomeMessage': welcomeMessage,
    'logoUrl': logoUrl,
    'canUpload': canUpload,
    'canSearchUsers': canSearchUsers,
    'extensions': extensions.toCacheMap(),
  };

  factory ForumInfo.fromCacheMap(Map<Object?, Object?> map) {
    final rawExtensions = map['extensions'];
    return ForumInfo(
      url: map['url']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      welcomeTitle: map['welcomeTitle']?.toString() ?? '',
      welcomeMessage: map['welcomeMessage']?.toString() ?? '',
      logoUrl: map['logoUrl']?.toString() ?? '',
      canUpload: map['canUpload'] == true,
      canSearchUsers: map['canSearchUsers'] == true,
      extensions: rawExtensions is Map
          ? ForumExtensionFlags.fromCacheMap(rawExtensions)
          : const ForumExtensionFlags(),
    );
  }
}
