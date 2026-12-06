/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:codegrove/data/api/flarum_transport_error.dart';
import 'package:codegrove/data/model/discussion_summary.dart';
import 'package:codegrove/data/model/messages.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/repository/search_repository.dart';
import 'package:codegrove/data/session/session_state.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:dio/dio.dart' show CancelToken, DioException;
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 「综合」分区里每个子分区最多展示的条数。
const int _kAllSectionPreviewCount = 5;

/// 单个分区的加载状态。
///
/// 每个分区独立持有列表、分页游标与刷新控制器，一个分区失败不影响其它分区。
class SearchSectionState<T> {
  SearchSectionState();

  final List<T> items = [];
  final EasyRefreshController refreshController = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );
  final ScrollController scrollController = ScrollController();
  CancelToken cancelToken = CancelToken();

  int offset = 0;
  bool hasMore = true;

  /// 首屏是否正在加载（用于骨架屏）。
  final RxBool isInitialLoading = true.obs;

  /// 是否正在请求中（防止并发触发）。
  final RxBool isLoading = false.obs;

  /// 最近一次加载是否失败（非权限类错误）。
  final RxBool hasError = false.obs;

  /// 分区不可用的原因（未登录 / 无权限 / 未安装扩展）；null 表示可用。
  final Rx<SearchBlockReason?> blocked = Rx<SearchBlockReason?>(null);

  /// 是否已经至少加载过一次。
  bool loaded = false;

  bool get isEmpty => items.isEmpty;

  void resetForRefresh() {
    offset = 0;
    hasMore = true;
    hasError.value = false;
    items.clear();
  }

  /// 取消进行中的请求并换一个新的 token（刷新时用）。
  void renewCancelToken() {
    if (!cancelToken.isCancelled) {
      cancelToken.cancel('Search section refreshed.');
    }
    cancelToken = CancelToken();
  }

  void dispose() {
    if (!cancelToken.isCancelled) {
      cancelToken.cancel('Search result closed.');
    }
    refreshController.dispose();
    scrollController.dispose();
  }
}

/// 「综合」分区的一条混排结果。
class SearchAllEntry {
  const SearchAllEntry.discussion(this.discussion)
    : post = null,
      user = null;

  const SearchAllEntry.post(this.post) : discussion = null, user = null;

  const SearchAllEntry.user(this.user) : discussion = null, post = null;

  final DiscussionSummary? discussion;
  final PostSearchHit? post;
  final UserInfo? user;
}

class SearchResultController extends GetxController {
  SearchResultController({required this.keyWord});

  final String keyWord;

  final SearchRepository _repository = getIt<SearchRepository>();
  final SessionState _session = getIt<SessionState>();
  final ForumRepository _forumRepo = getIt<ForumRepository>();

  /// 当前选中的分区。
  final Rx<SearchSection> currentSection = SearchSection.all.obs;

  late final SearchSectionState<DiscussionSummary> discussions =
      SearchSectionState<DiscussionSummary>();
  late final SearchSectionState<PostSearchHit> posts =
      SearchSectionState<PostSearchHit>();
  late final SearchSectionState<UserInfo> users = SearchSectionState<UserInfo>();
  late final SearchSectionState<DialogInfo> messages =
      SearchSectionState<DialogInfo>();

  /// 「综合」分区：各分区前几条的混排。
  final RxList<SearchAllEntry> allEntries = <SearchAllEntry>[].obs;
  final RxBool isAllLoading = true.obs;
  final RxBool allHasError = false.obs;

  static const int pageSize = 20;

  bool get isLoggedIn => _session.current.isAuthenticated;
  int? get currentUserId => _session.current.userId;

  /// 论坛是否允许当前用户搜索用户（`/api` 根属性 `canSearchUsers`）。
  ///
  /// 缓存里没有论坛信息时保守地返回 true，让请求本身去判断权限。
  bool get canSearchUsers =>
      _forumRepo.cachedForumInfo?.canSearchUsers ?? true;

  @override
  void onInit() {
    super.onInit();
    // 首屏只加载「综合」，其它分区切到时再懒加载。
    loadAll();
  }

  void selectSection(SearchSection section) {
    if (currentSection.value == section) return;
    currentSection.value = section;
    final state = _stateOf(section);
    if (state != null && !state.loaded && !state.isLoading.value) {
      _loadSection(section);
    }
  }

  /// 返回分区对应的状态；「综合」没有独立状态，返回 null。
  SearchSectionState<Object?>? _stateOf(SearchSection section) {
    switch (section) {
      case SearchSection.all:
        return null;
      case SearchSection.discussions:
        return discussions;
      case SearchSection.posts:
        return posts;
      case SearchSection.users:
        return users;
      case SearchSection.messages:
        return messages;
    }
  }

  // ─────────────────────────── 综合 ───────────────────────────

  Future<void> loadAll() async {
    isAllLoading.value = true;
    allHasError.value = false;
    try {
      final results = await Future.wait([
        _repository.searchDiscussions(
          key: keyWord,
          limit: _kAllSectionPreviewCount,
        ),
        _repository.searchPosts(key: keyWord, limit: _kAllSectionPreviewCount),
        if (canSearchUsers)
          _repository.searchUsers(
            key: keyWord,
            loggedIn: isLoggedIn,
            limit: _kAllSectionPreviewCount,
          ),
      ]);
      final entries = <SearchAllEntry>[];
      final discussionResult =
          results[0] as PagedRepoResult<DiscussionSummary>;
      if (discussionResult.isSuccess) {
        entries.addAll(
          (discussionResult.data ?? const []).map(SearchAllEntry.discussion),
        );
      }
      final postPage = results[1] as SearchSectionPage<PostSearchHit>;
      entries.addAll(postPage.items.map(SearchAllEntry.post));
      if (canSearchUsers && results.length > 2) {
        final userPage = results[2] as SearchSectionPage<UserInfo>;
        entries.addAll(userPage.items.map(SearchAllEntry.user));
      }
      allEntries.assignAll(entries);
    } catch (error, stackTrace) {
      if (error is DioException && CancelToken.isCancel(error)) return;
      LogUtil.errorE('[SearchResult] load all failed', error, stackTrace);
      allHasError.value = true;
    } finally {
      isAllLoading.value = false;
    }
  }

  // ─────────────────────────── 分区加载 ───────────────────────────

  Future<void> _loadSection(SearchSection section) async {
    switch (section) {
      case SearchSection.all:
        return;
      case SearchSection.discussions:
        await _loadDiscussions();
      case SearchSection.posts:
        await _loadPosts();
      case SearchSection.users:
        await _loadUsers();
      case SearchSection.messages:
        await _loadMessages();
    }
  }

  Future<void> _loadDiscussions() async {
    final state = discussions;
    if (!state.hasMore || state.isLoading.value) return;
    state.isLoading.value = true;
    try {
      final result = await _repository.searchDiscussions(
        key: keyWord,
        offset: state.offset,
        limit: pageSize,
        cancelToken: state.cancelToken,
      );
      if (result.isFailure) {
        if (result.error?.type == RepoErrorType.cancelled) return;
        state.hasError.value = true;
        return;
      }
      final list = result.data ?? const <DiscussionSummary>[];
      state.items.addAll(list);
      state.offset += list.length;
      state.hasMore = result.hasMore && list.isNotEmpty;
      state.hasError.value = false;
      state.loaded = true;
    } catch (error, stackTrace) {
      LogUtil.errorE('[SearchResult] discussions failed', error, stackTrace);
      state.hasError.value = true;
    } finally {
      state.isLoading.value = false;
      state.isInitialLoading.value = false;
    }
  }

  Future<void> _loadPosts() async {
    final state = posts;
    if (!state.hasMore || state.isLoading.value) return;
    state.isLoading.value = true;
    try {
      final page = await _repository.searchPosts(
        key: keyWord,
        offset: state.offset,
        limit: pageSize,
        cancelToken: state.cancelToken,
      );
      if (page.isBlocked) {
        state.blocked.value = page.blocked;
        state.hasMore = false;
        state.loaded = true;
        return;
      }
      state.items.addAll(page.items);
      state.offset += page.items.length;
      state.hasMore = page.hasMore && page.items.isNotEmpty;
      state.hasError.value = false;
      state.loaded = true;
    } catch (error, stackTrace) {
      if (_isCancelled(error)) return;
      LogUtil.errorE('[SearchResult] posts failed', error, stackTrace);
      state.hasError.value = true;
    } finally {
      state.isLoading.value = false;
      state.isInitialLoading.value = false;
    }
  }

  Future<void> _loadUsers() async {
    final state = users;
    if (!state.hasMore || state.isLoading.value) return;
    state.isLoading.value = true;
    try {
      final page = await _repository.searchUsers(
        key: keyWord,
        loggedIn: isLoggedIn,
        offset: state.offset,
        limit: pageSize,
        cancelToken: state.cancelToken,
      );
      if (page.isBlocked) {
        state.blocked.value = page.blocked;
        state.hasMore = false;
        state.loaded = true;
        return;
      }
      state.items.addAll(page.items);
      state.offset += page.items.length;
      state.hasMore = page.hasMore && page.items.isNotEmpty;
      state.hasError.value = false;
      state.loaded = true;
    } catch (error, stackTrace) {
      if (_isCancelled(error)) return;
      LogUtil.errorE('[SearchResult] users failed', error, stackTrace);
      state.hasError.value = true;
    } finally {
      state.isLoading.value = false;
      state.isInitialLoading.value = false;
    }
  }

  Future<void> _loadMessages() async {
    final state = messages;
    if (!state.hasMore || state.isLoading.value) return;
    state.isLoading.value = true;
    try {
      final page = await _repository.searchDialogs(
        key: keyWord,
        loggedIn: isLoggedIn,
        currentUserId: currentUserId,
        offset: state.offset,
        limit: pageSize,
        cancelToken: state.cancelToken,
      );
      if (page.isBlocked) {
        state.blocked.value = page.blocked;
        state.hasMore = false;
        state.loaded = true;
        return;
      }
      state.items.addAll(page.items);
      state.offset += page.items.length;
      state.hasMore = page.hasMore && page.items.isNotEmpty;
      state.hasError.value = false;
      state.loaded = true;
    } catch (error, stackTrace) {
      if (_isCancelled(error)) return;
      LogUtil.errorE('[SearchResult] messages failed', error, stackTrace);
      state.hasError.value = true;
    } finally {
      state.isLoading.value = false;
      state.isInitialLoading.value = false;
    }
  }

  bool _isCancelled(Object error) {
    if (error is FlarumTransportError) return error.cancelled;
    return error is DioException && CancelToken.isCancel(error);
  }

  // ─────────────────────────── 刷新 / 加载更多 ───────────────────────────

  Future<void> onRefresh(SearchSection section) async {
    final state = _stateOf(section);
    if (state == null) {
      await loadAll();
      return;
    }
    state.isInitialLoading.value = state.items.isEmpty;
    state.renewCancelToken();
    state.resetForRefresh();
    state.blocked.value = null;
    await _loadSection(section);
    if (state.hasError.value) {
      state.refreshController.finishRefresh(IndicatorResult.fail);
    } else {
      state.refreshController.finishRefresh();
      state.refreshController.resetFooter();
    }
  }

  Future<void> onLoad(SearchSection section) async {
    final state = _stateOf(section);
    if (state == null) return;
    if (state.items.isEmpty) state.isInitialLoading.value = true;
    if (!state.hasMore) {
      state.refreshController.finishLoad(IndicatorResult.noMore);
      state.isInitialLoading.value = false;
      return;
    }
    await _loadSection(section);
    if (state.hasError.value) {
      state.refreshController.finishLoad(IndicatorResult.fail);
    } else if (state.hasMore) {
      state.refreshController.finishLoad();
    } else {
      state.refreshController.finishLoad(IndicatorResult.noMore);
    }
    state.isInitialLoading.value = false;
  }

  @override
  void onClose() {
    discussions.dispose();
    posts.dispose();
    users.dispose();
    messages.dispose();
    super.onClose();
  }
}
