/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:codegrove/data/api/flarum_api_client.dart';
import 'package:codegrove/data/api/flarum_query.dart';
import 'package:codegrove/data/api/json_api/json_api_document.dart';
import 'package:codegrove/data/api/json_api/json_api_resource.dart';
import 'package:codegrove/data/api/mappers/mapper_support.dart';
import 'package:codegrove/data/api/mappers/user_mapper.dart';
import 'package:codegrove/data/api/services/api_parsing.dart';
import 'package:codegrove/data/json/json_reader.dart';
import 'package:codegrove/data/model/messages.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:dio/dio.dart' show CancelToken;

/// flarum/messages 扩展（v2.x）的 API 客户端。
///
/// 协议要点（已对照扩展源码核实）：
/// - `GET /api/dialogs`：对话列表，**必须登录**（未登录返回 401）。
///   默认按 `-lastMessageAt` 排序，支持 `page[offset]` / `page[limit]`。
///   **没有 `filter[q]`**：网页端的「搜索对话」是前端按标题过滤，
///   因此客户端的关键词过滤也只能在本地完成。
/// - 字段：`title` / `name` / `type` / `lastMessageAt` / `createdAt` /
///   `unreadCount` / `lastMessageId` / `lastReadMessageId` / `canSendMessage`。
/// - 关系：`users` / `lastMessage` / `lastMessageUser` / `firstMessage` / `groups`。
/// - `GET /api/dialog-messages?filter[dialog]=<id>`：某个对话的消息，
///   支持 `page[near]` 与 `sort=number`。
class MessagesApi {
  MessagesApi(this.client);

  final FlarumApiClient client;

  static const String _dialogsPath = '/api/dialogs';

  /// 拉取当前用户的对话列表。
  ///
  /// 未登录时服务端返回 401，调用方应据此提示登录而不是当作错误。
  Future<DialogPage> list({
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final query = FlarumQuery()
        .page(offset: offset, limit: limit)
        .sort('-lastMessageAt')
        .include(['users', 'lastMessageUser', 'lastMessage'])
        .fields('dialogs', const [
          'title',
          'name',
          'type',
          'createdAt',
          'lastMessageAt',
          'unreadCount',
          'lastMessageId',
          'lastReadMessageId',
          'canSendMessage',
          'users',
          'lastMessageUser',
          'lastMessage',
        ])
        .fields('users', const [
          'username',
          'displayName',
          'avatarUrl',
          'slug',
        ])
        .fields('dialog-messages', const ['content', 'createdAt', 'number']);
    final response = await client.get<Object?>(
      _dialogsPath,
      query: query.build(),
      cancelToken: cancelToken,
    );
    return parsePage(documentOf(response.data));
  }

  // ─────────────────────────── 解析 ───────────────────────────

  static DialogPage parsePage(JsonApiDocument document) {
    const userMapper = UserMapper();
    final items = <DialogInfo>[];
    for (final resource in documentResources(document)) {
      if (resource.type != 'dialogs') continue;
      final item = parseItem(resource, document: document, userMapper: userMapper);
      if (item != null) items.add(item);
    }
    final next = document.links['next']?.toString();
    return DialogPage(
      items: items,
      nextUrl: next == null || next.isEmpty ? null : next,
      total: int.tryParse(document.meta['total']?.toString() ?? ''),
    );
  }

  static DialogInfo? parseItem(
    JsonApiResource resource, {
    required JsonApiDocument document,
    UserMapper userMapper = const UserMapper(),
  }) {
    if (resource.type != 'dialogs') return null;
    final attrs = JsonReader(resource.attributes);

    final users = <UserInfo>[
      for (final user in document.includedMany(resource, 'users'))
        userMapper.resourceItem(user, document: document),
    ];
    final lastMessageUserResource = document.includedOne(
      resource,
      'lastMessageUser',
    );
    final lastMessageResource = document.includedOne(resource, 'lastMessage');

    // 标题：2.x 用 `title`，早期版本用 `name`。
    var title = attrs.string('title').trim();
    if (title.isEmpty) title = attrs.string('name').trim();

    return DialogInfo(
      id: resource.intId,
      title: title,
      type: attrs.string('type', 'private'),
      createdAt: attrs.dateTime('createdAt', DateTime.utc(1980)),
      lastMessageAt: attrs.dateTime(
        'lastMessageAt',
        attrs.dateTime('createdAt', DateTime.utc(1980)),
      ),
      unreadCount: attrs.integer('unreadCount'),
      lastMessageId: attrs.integer('lastMessageId'),
      lastReadMessageId: attrs.integer('lastReadMessageId'),
      canSendMessage: attrs.boolean('canSendMessage', true),
      users: users,
      lastMessageUser: lastMessageUserResource == null
          ? null
          : userMapper.resourceItem(lastMessageUserResource, document: document),
      lastMessagePreview: lastMessageResource == null
          ? ''
          : _previewOf(lastMessageResource),
    );
  }

  /// 从 `dialog-messages` 资源提取纯文本摘要。
  ///
  /// 服务端下发的是已渲染的 HTML（`contentHtml`）或原始 Markdown
  /// （`content`），这里只做去标签与截断，不做完整解析。
  static String _previewOf(JsonApiResource resource) {
    final attrs = JsonReader(resource.attributes);
    var text = attrs.string('contentHtml').trim();
    if (text.isEmpty) text = attrs.string('content').trim();
    if (text.isEmpty) return '';
    text = text
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), ' ')
        .replaceAll(RegExp(r'\[([^\]]*)\]\([^)]*\)'), r'$1')
        .replaceAll(RegExp(r'[#*_`>~]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    const maxLength = 80;
    if (text.length <= maxLength) return text;
    return '${text.substring(0, maxLength)}…';
  }
}
