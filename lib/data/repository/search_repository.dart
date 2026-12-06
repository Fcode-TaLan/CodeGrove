/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:codegrove/data/api/extensions/messages_api.dart';
import 'package:codegrove/data/api/flarum_transport_error.dart';
import 'package:codegrove/data/api/services/post_api.dart';
import 'package:codegrove/data/api/services/user_api.dart';
import 'package:codegrove/data/model/discussion_summary.dart';
import 'package:codegrove/data/model/messages.dart';
import 'package:codegrove/data/model/posts.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/discussion_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/utils/html_utils.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:dio/dio.dart' show CancelToken;

/// 搜索分区。
///
/// 顺序即结果页 Tab 的顺序：「综合」是其余四类的混排预览。
enum SearchSection { all, discussions, posts, users, messages }

/// 回复搜索的一条命中：回复本身 + 所属讨论（用于展示标题与跳转）。
class PostSearchHit {
  const PostSearchHit({required this.post, this.discussion});

  final PostInfo post;
  final DiscussionSummary? discussion;
}

/// 某一分区的一页搜索结果。
///
/// [blocked] 表示该分区因权限 / 登录态不可用（不是网络错误），
/// 页面据此显示引导文案而不是「加载失败」。
class SearchSectionPage<T> {
  const SearchSectionPage({
    required this.items,
    this.hasMore = false,
    this.blocked,
  });

  final List<T> items;
  final bool hasMore;
  final SearchBlockReason? blocked;

  bool get isBlocked => blocked != null;

  static SearchSectionPage<T> empty<T>() => SearchSectionPage<T>(items: []);
}

/// 分区不可用的原因。
enum SearchBlockReason {
  /// 未登录（私信 / 用户搜索需要登录）。
  loginRequired,

  /// 已登录但当前用户组没有搜索用户的权限（Flarum `searchUsers`）。
  noPermission,

  /// 论坛未安装对应扩展（flarum/messages）。
  unavailable,
}

/// 搜索仓库：聚合讨论 / 回复 / 用户 / 私信四类数据源。
///
/// 各分区相互独立，一个分区失败不影响其它分区；「综合」分区由
/// 调用方分别拉取各分区的前几条后自行混排。
class SearchRepository {
  SearchRepository({
    required this.discussionRepo,
    required this.postApi,
    required this.userApi,
    required this.messagesApi,
  });

  final DiscussionRepository discussionRepo;
  final PostApi postApi;
  final UserApi userApi;
  final MessagesApi messagesApi;

  // ─────────────────────────── 讨论 ───────────────────────────

  Future<PagedRepoResult<DiscussionSummary>> searchDiscussions({
    required String key,
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) {
    return discussionRepo.searchDiscuss(
      key: key,
      offset: offset,
      limit: limit,
      cancelToken: cancelToken,
    );
  }

  // ─────────────────────────── 回复 ───────────────────────────

  Future<SearchSectionPage<PostSearchHit>> searchPosts({
    required String key,
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    try {
      final page = await postApi.search(
        key: key,
        offset: offset,
        limit: limit,
        cancelToken: cancelToken,
      );
      final hits = <PostSearchHit>[];
      for (final post in page.posts.posts.values) {
        final discussion = page.posts.discussions[post.discussion];
        hits.add(
          PostSearchHit(
            post: _withPreview(post),
            discussion: discussion?.toSummary(),
          ),
        );
      }
      return SearchSectionPage(
        items: hits,
        hasMore: page.hasMore || hits.length >= limit,
      );
    } on FlarumTransportError catch (error) {
      if (error.cancelled) rethrow;
      LogUtil.errorE('[SearchRepository] posts search failed', error, null);
      final blocked = _blockReasonOf(error);
      if (blocked != null) {
        return SearchSectionPage(items: const [], blocked: blocked);
      }
      rethrow;
    }
  }

  /// 回复正文在列表里只展示摘要：去 HTML、截断到 120 字。
  PostInfo _withPreview(PostInfo post) {
    final text = htmlToPlainText(post.contentHtml).trim();
    if (text.isEmpty) return post;
    const maxLength = 120;
    final preview = text.length <= maxLength
        ? text
        : '${text.substring(0, maxLength)}…';
    return post.copyWith(contentHtml: '<p>$preview</p>');
  }

  // ─────────────────────────── 用户 ───────────────────────────

  /// 用户搜索（Flarum 核心 `GET /api/users?filter[q]=`）。
  ///
  /// 需要 `searchUsers` 权限：未登录返回 401/403，无权限返回 403。
  /// 两者都映射为 [SearchBlockReason]，页面显示引导而不是报错。
  Future<SearchSectionPage<UserInfo>> searchUsers({
    required String key,
    required bool loggedIn,
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    if (!loggedIn) {
      return const SearchSectionPage(
        items: [],
        blocked: SearchBlockReason.loginRequired,
      );
    }
    try {
      final page = await userApi.directory(
        q: key,
        offset: offset,
        limit: limit,
        cancelToken: cancelToken,
      );
      final items = page?.items ?? const <UserInfo>[];
      return SearchSectionPage(
        items: items,
        hasMore: (page?.hasMore ?? false) || items.length >= limit,
      );
    } on FlarumTransportError catch (error) {
      if (error.cancelled) rethrow;
      final blocked = _blockReasonOf(error);
      if (blocked != null) {
        return SearchSectionPage(items: const [], blocked: blocked);
      }
      LogUtil.errorE('[SearchRepository] users search failed', error, null);
      rethrow;
    }
  }

  // ─────────────────────────── 私信 ───────────────────────────

  /// 私信搜索。
  ///
  /// flarum/messages 的 `/api/dialogs` **没有** `filter[q]`（网页端也是
  /// 前端按标题过滤），因此这里拉取对话列表后在本地按标题 / 参与者
  /// 昵称过滤。为避免一次拉取过多，最多扫描 [maxScan] 条对话。
  Future<SearchSectionPage<DialogInfo>> searchDialogs({
    required String key,
    required bool loggedIn,
    int? currentUserId,
    int offset = 0,
    int limit = 20,
    int maxScan = 200,
    CancelToken? cancelToken,
  }) async {
    if (!loggedIn) {
      return const SearchSectionPage(
        items: [],
        blocked: SearchBlockReason.loginRequired,
      );
    }
    final keyword = key.trim().toLowerCase();
    if (keyword.isEmpty) return SearchSectionPage.empty();

    try {
      final matched = <DialogInfo>[];
      var scanOffset = 0;
      const scanLimit = 50;
      var hasMoreDialogs = true;
      while (hasMoreDialogs && scanOffset < maxScan) {
        final page = await messagesApi.list(
          offset: scanOffset,
          limit: scanLimit,
          cancelToken: cancelToken,
        );
        for (final dialog in page.items) {
          if (_dialogMatches(dialog, keyword, currentUserId)) {
            matched.add(dialog);
          }
        }
        hasMoreDialogs = page.hasMore;
        scanOffset += page.items.length;
        if (page.items.isEmpty) break;
      }
      final start = offset.clamp(0, matched.length);
      final end = (start + limit).clamp(start, matched.length);
      return SearchSectionPage(
        items: matched.sublist(start, end),
        // 本地过滤无法得知「还有没有」，扫描到上限时保守地认为可能还有。
        hasMore: hasMoreDialogs && scanOffset >= maxScan,
      );
    } on FlarumTransportError catch (error) {
      if (error.cancelled) rethrow;
      final blocked = _blockReasonOf(error);
      if (blocked != null) {
        return SearchSectionPage(items: const [], blocked: blocked);
      }
      LogUtil.errorE('[SearchRepository] dialogs search failed', error, null);
      rethrow;
    }
  }

  bool _dialogMatches(DialogInfo dialog, String keyword, int? currentUserId) {
    if (dialog.title.toLowerCase().contains(keyword)) return true;
    final display = dialog.displayTitle(currentUserId: currentUserId);
    if (display.toLowerCase().contains(keyword)) return true;
    for (final user in dialog.users) {
      if (user.username.toLowerCase().contains(keyword)) return true;
      if (user.displayName.toLowerCase().contains(keyword)) return true;
    }
    return false;
  }

  // ─────────────────────────── 工具 ───────────────────────────

  /// 把 HTTP 状态映射为「分区不可用」原因；不是权限类错误时返回 null。
  static SearchBlockReason? _blockReasonOf(FlarumTransportError error) {
    final status = error.statusCode ?? 0;
    if (status == 401) return SearchBlockReason.loginRequired;
    if (status == 404) return SearchBlockReason.unavailable;
    if (status == 403) {
      return error.isAuthExpired
          ? SearchBlockReason.loginRequired
          : SearchBlockReason.noPermission;
    }
    return null;
  }
}
