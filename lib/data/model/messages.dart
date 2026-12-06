/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:flutter/foundation.dart';

import 'users.dart';

/// flarum/messages 扩展的私信对话（JSON:API `dialogs` 资源）。
///
/// 一个对话是两个或多个用户之间的私信线程；[title] 由服务端根据
/// 参与者昵称自动生成（群聊可自定义），[type] 为 `private` / `group`。
@immutable
class DialogInfo {
  const DialogInfo({
    required this.id,
    required this.title,
    required this.type,
    required this.createdAt,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.lastMessageId,
    required this.lastReadMessageId,
    required this.canSendMessage,
    this.users = const [],
    this.lastMessageUser,
    this.lastMessagePreview = '',
  });

  final int id;

  /// 对话标题。服务端默认用参与者昵称拼接，可能为空。
  final String title;

  /// `private`（一对一）或 `group`（群聊）。
  final String type;

  final DateTime createdAt;
  final DateTime lastMessageAt;

  /// 当前用户在该对话中的未读消息数。
  final int unreadCount;
  final int lastMessageId;
  final int lastReadMessageId;

  /// 当前用户是否还能在该对话中发言。
  final bool canSendMessage;

  /// 对话参与者（不含当前用户时由调用方自行过滤）。
  final List<UserInfo> users;

  /// 最后一条消息的发送者。
  final UserInfo? lastMessageUser;

  /// 最后一条消息的纯文本摘要（服务端不一定下发，可能为空）。
  final String lastMessagePreview;

  bool get isGroup => type == 'group';
  bool get hasUnread => unreadCount > 0;

  /// 面向当前用户的展示标题：优先服务端标题，否则用参与者昵称拼接。
  ///
  /// [currentUserId] 用于把自己从参与者里剔除，避免标题里出现「我、张三」。
  String displayTitle({int? currentUserId}) {
    final trimmed = title.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final others = users.where(
      (user) => currentUserId == null || user.id != currentUserId,
    );
    final names = others
        .map((user) => user.displayName.trim())
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
    if (names.isEmpty) return '';
    return names.join('、');
  }

  /// 对话对面的头像（一对一取对方，群聊取第一个参与者）。
  String avatarUrl({int? currentUserId}) {
    final others = users.where(
      (user) => currentUserId == null || user.id != currentUserId,
    );
    for (final user in others) {
      final url = user.avatarUrl.trim();
      if (url.isNotEmpty) return url;
    }
    return '';
  }
}

/// 私信对话列表的一页结果。
@immutable
class DialogPage {
  const DialogPage({required this.items, this.nextUrl, this.total});

  final List<DialogInfo> items;
  final String? nextUrl;
  final int? total;

  bool get hasMore => nextUrl != null && nextUrl!.isNotEmpty;
}
