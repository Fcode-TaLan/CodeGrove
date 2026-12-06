/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/data/model/discussion_summary.dart';
import 'package:codegrove/data/model/discussions.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/model/posts.dart';
import 'package:codegrove/data/model/tags.dart';
import 'package:codegrove/data/repository/discussion_repo.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/post_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/repository/user_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/post_detail/reply_util.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:get/get.dart';

enum ReplySort { hot, oldest, newest }

int replyCountFromCommentCount(int commentCount) {
  return commentCount <= 1 ? 0 : commentCount - 1;
}

int compareReplyHotness(PostInfo left, PostInfo right) {
  final likesComparison = right.likes.compareTo(left.likes);
  if (likesComparison != 0) return likesComparison;
  return left.number.compareTo(right.number);
}

class PostPageController extends GetxController {
  PostPageController({required this.discussion}) {
    replyCount.value = replyCountFromCommentCount(discussion.commentCount);
    tags.assignAll(discussion.tags);
  }

  final DiscussionSummary discussion;
  final RxInt viewCount = (-1).obs;
  final RxList<TagInfo> tags = <TagInfo>[].obs;

  final RxInt replyCount = 0.obs;
  final Rx<ReplySort> replySort = ReplySort.hot.obs;
  final RxString content = AppLocalizations.of(
    Get.context!,
  )!.postContentLoadingHtml.obs;

  final RxList<PostInfo> replyItems = <PostInfo>[].obs;
  final RxList<PostInfo> newReplyItems = <PostInfo>[].obs;
  final RxBool isReplyLoading = true.obs;
  final RxInt subscription = 0.obs;
  final RxBool isFollowUpdating = false.obs;
  final RxBool showBackToTop = false.obs;

  final EasyRefreshController refreshController = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );
  final discussionRepo = getIt<DiscussionRepository>();
  final postRepo = getIt<PostRepository>();
  final forumRepo = getIt<ForumRepository>();
  final userRepo = getIt<UserRepo>();
  final ScrollController scrollController = ScrollController();
  final Rxn<PostInfo> firstPost = Rxn<PostInfo>();

  /// 讨论详情（含最佳答案 / 锁定 / 审核等扩展状态），在 [_loadMetadata] 中填充。
  final Rxn<DiscussionDetail> discussionDetail = Rxn<DiscussionDetail>();

  /// 正在进行扩展操作（反应 / 审核 / 举报 / 采纳）的帖子 id，用于按钮 loading。
  final RxSet<int> busyPostIds = <int>{}.obs;
  final RxBool isBestAnswerUpdating = false.obs;
  final CancelToken _cancelToken = CancelToken();

  bool get canUseInteractiveActions => userRepo.isLogin;

  /// 论坛扩展开关（反应列表、是否允许匿名反应等）。
  ForumExtensionFlags get extensions =>
      forumRepo.cachedForumInfo?.extensions ?? const ForumExtensionFlags();

  /// 当前用户是否可以对帖子表态（登录，或论坛允许匿名反应）。
  bool get canReact => userRepo.isLogin || extensions.reactionsAllowAnonymous;

  @override
  void onInit() {
    super.onInit();
    scrollController.addListener(_handleScroll);
    viewCount.value = discussion.viewCount;
    subscription.value = discussion.subscription;
    unawaited(_loadInitialPosts());
    unawaited(_loadMetadata());
  }

  Future<void> _loadInitialPosts() async {
    try {
      isReplyLoading.value = true;
      final result = await postRepo.getInitialPostPage(
        discussionId: discussion.id,
        replyLimit: _pageSize,
        cancelToken: _cancelToken,
      );
      if (result.error?.type == RepoErrorType.cancelled) return;
      final bundle = result.data;
      final r = bundle?.firstPost;
      if (r == null) {
        LogUtil.error(
          "[PostDetail] Failed to fetch post content (content is null).",
        );
        final l10n = AppLocalizations.of(Get.context!)!;
        content.value = l10n.postContentUnavailableHtml;
        SnackbarUtils.showMessage(msg: l10n.postContentUnavailable);
        return;
      }
      firstPost.value = r;
      content.value = r.contentHtml.trim().isEmpty
          ? AppLocalizations.of(Get.context!)!.postContentUnavailableHtml
          : r.contentHtml;
      replyItems.assignAll(bundle!.replies);
      _sortRepliesByHotness();
      if (replyCount.value == 0 && replyItems.isNotEmpty) {
        replyCount.value = replyItems.length;
      }
      _offset = bundle.replies.length + 1;
      _hasMore = bundle.hasMore;
    } catch (e, s) {
      LogUtil.errorE(
        "[PostDetail] Failed to fetch post content with error.",
        e,
        s,
      );
    } finally {
      isReplyLoading.value = false;
    }
  }

  Future<void> _loadMetadata() async {
    final result = await discussionRepo.getDiscussionById(
      discussion.id,
      cancelToken: _cancelToken,
    );
    if (result.error?.type == RepoErrorType.cancelled) return;
    final info = result.data;
    if (info == null || isClosed) return;
    viewCount.value = info.views;
    tags.assignAll(info.tags);
    subscription.value = info.subscription;
    replyCount.value = replyCountFromCommentCount(info.commentCount);
    discussionDetail.value = info;
  }

  // ─────────────────────────── 状态更新 ───────────────────────────

  /// 用 [post] 替换本地同 id 的帖子（首帖 / 回复列表 / 新回复列表）。
  void updatePost(PostInfo post) {
    if (firstPost.value?.id == post.id) {
      firstPost.value = post;
      if (post.contentHtml.trim().isNotEmpty) {
        content.value = post.contentHtml;
      }
    }
    _replaceIn(replyItems, post);
    _replaceIn(newReplyItems, post);
  }

  void _replaceIn(RxList<PostInfo> list, PostInfo post) {
    final index = list.indexWhere((e) => e.id == post.id);
    if (index >= 0) list[index] = post;
  }

  /// 按 id 查找本地帖子（首帖优先）。
  PostInfo? postById(int id) {
    if (firstPost.value?.id == id) return firstPost.value;
    for (final post in replyItems) {
      if (post.id == id) return post;
    }
    for (final post in newReplyItems) {
      if (post.id == id) return post;
    }
    return null;
  }

  /// 用 [detail] 覆盖讨论详情，并同步派生的摘要状态。
  void updateDiscussion(DiscussionDetail detail) {
    discussionDetail.value = detail;
    viewCount.value = detail.views;
    tags.assignAll(detail.tags);
    subscription.value = detail.subscription;
    replyCount.value = replyCountFromCommentCount(detail.commentCount);
  }

  /// 最佳答案变更后，同步所有帖子的 [PostInfo.isBestAnswer] 标记。
  void applyBestAnswer(int? postId) {
    final detail = discussionDetail.value;
    if (detail != null) {
      updateDiscussion(
        detail.copyWith(
          hasBestAnswer: postId != null,
          bestAnswerPostId: postId,
          bestAnswerSetAt: postId == null ? null : DateTime.now(),
        ),
      );
    }
    void mark(PostInfo post) {
      final next = post.id == postId;
      if (post.isBestAnswer != next) {
        updatePost(post.copyWith(isBestAnswer: next));
      }
    }

    final first = firstPost.value;
    if (first != null) mark(first);
    for (final post in replyItems.toList()) {
      mark(post);
    }
    for (final post in newReplyItems.toList()) {
      mark(post);
    }
  }

  // ─────────────────────────── 扩展操作 ───────────────────────────

  bool isPostBusy(int id) => busyPostIds.contains(id);

  /// 给帖子添加 / 切换 / 取消反应（fof-reactions）。
  ///
  /// 先乐观更新本地计数，失败时回滚。[reactionId] 为 null 表示取消。
  Future<bool> reactToPost(PostInfo post, String? reactionId) async {
    if (isPostBusy(post.id)) return false;
    final previous = post;
    final optimistic = post.withReaction(reactionId);
    updatePost(optimistic);
    busyPostIds.add(post.id);
    try {
      final result = await postRepo.reactToPost(post.id.toString(), reactionId);
      if (result.isTokenExpired) {
        updatePost(previous);
        userRepo.logout();
        SnackbarUtils.showMessage(msg: _l10n.authLoginExpired);
        return false;
      }
      final updated = result.data;
      if (updated == null) {
        updatePost(previous);
        SnackbarUtils.showMessage(
          title: _l10n.postReactionFailedTitle,
          msg: _l10n.postReactionFailedNetwork,
        );
        return false;
      }
      // 服务端返回的帖子可能缺少本地已加载的用户信息，保留之。
      updatePost(
        updated.user == null ? updated.copyWith(user: previous.user) : updated,
      );
      return true;
    } finally {
      busyPostIds.remove(post.id);
    }
  }

  /// 审核通过帖子（flarum-approval）。
  Future<bool> approvePost(PostInfo post) async {
    if (isPostBusy(post.id)) return false;
    busyPostIds.add(post.id);
    try {
      final result = await postRepo.approvePost(post.id.toString());
      if (result.isTokenExpired) {
        userRepo.logout();
        SnackbarUtils.showMessage(msg: _l10n.authLoginExpired);
        return false;
      }
      final updated = result.data;
      if (updated == null) {
        SnackbarUtils.showMessage(
          title: _l10n.postApproveFailedTitle,
          msg: _l10n.postApproveFailedNetwork,
        );
        return false;
      }
      updatePost(
        updated.copyWith(isApproved: true, user: updated.user ?? post.user),
      );
      SnackbarUtils.showSuccess(msg: _l10n.postApproveSuccess);
      return true;
    } finally {
      busyPostIds.remove(post.id);
    }
  }

  /// 举报帖子（flarum-flags）。
  Future<bool> flagPost(
    PostInfo post, {
    required String reason,
    String? detail,
  }) async {
    if (isPostBusy(post.id)) return false;
    busyPostIds.add(post.id);
    try {
      final result = await postRepo.flagPost(
        post.id.toString(),
        reason: reason,
        detail: detail,
      );
      if (result.isTokenExpired) {
        userRepo.logout();
        SnackbarUtils.showMessage(msg: _l10n.authLoginExpired);
        return false;
      }
      if (result.isFailure) {
        SnackbarUtils.showMessage(
          title: _l10n.postFlagFailedTitle,
          msg: _l10n.postFlagFailedNetwork,
        );
        return false;
      }
      SnackbarUtils.showSuccess(msg: _l10n.postFlagSuccess);
      return true;
    } finally {
      busyPostIds.remove(post.id);
    }
  }

  /// 将 [post] 设为最佳答案；若已是最佳答案则取消（fof-best-answer）。
  Future<bool> toggleBestAnswer(PostInfo post) async {
    if (isBestAnswerUpdating.value) return false;
    final detail = discussionDetail.value;
    if (detail == null) return false;
    final isCurrent = detail.bestAnswerPostId == post.id;
    isBestAnswerUpdating.value = true;
    try {
      final result = await postRepo.setBestAnswer(
        discussionId: discussion.id,
        postId: isCurrent ? null : post.id.toString(),
      );
      if (result.isTokenExpired) {
        userRepo.logout();
        SnackbarUtils.showMessage(msg: _l10n.authLoginExpired);
        return false;
      }
      final updated = result.data;
      if (updated == null) {
        SnackbarUtils.showMessage(
          title: _l10n.postBestAnswerFailedTitle,
          msg: _l10n.postBestAnswerFailedNetwork,
        );
        return false;
      }
      updateDiscussion(updated);
      applyBestAnswer(updated.bestAnswerPostId);
      SnackbarUtils.showSuccess(
        msg: isCurrent
            ? _l10n.postBestAnswerRemoved
            : _l10n.postBestAnswerSuccess,
      );
      return true;
    } finally {
      isBestAnswerUpdating.value = false;
    }
  }

  /// 锁定 / 解锁讨论（flarum-lock）。
  Future<bool> setDiscussionLocked(bool locked) async {
    final detail = discussionDetail.value;
    if (detail == null || isBestAnswerUpdating.value) return false;
    isBestAnswerUpdating.value = true;
    try {
      final result = await postRepo.setDiscussionLocked(discussion.id, locked);
      if (result.isTokenExpired) {
        userRepo.logout();
        SnackbarUtils.showMessage(msg: _l10n.authLoginExpired);
        return false;
      }
      if (result.isFailure) {
        SnackbarUtils.showMessage(
          title: _l10n.postLockFailedTitle,
          msg: _l10n.postLockFailedNetwork,
        );
        return false;
      }
      updateDiscussion(detail.copyWith(isLocked: locked));
      SnackbarUtils.showSuccess(
        msg: locked
            ? _l10n.discussionLockedLabel
            : _l10n.discussionUnlockedLabel,
      );
      return true;
    } finally {
      isBestAnswerUpdating.value = false;
    }
  }

  AppLocalizations get _l10n => AppLocalizations.of(Get.context!)!;

  Future<bool> toggleDiscussionFollow() async {
    if (isFollowUpdating.value) {
      return false;
    }

    final targetFollow = subscription.value != 1;
    isFollowUpdating.value = true;
    try {
      final result = await discussionRepo.setDiscussionFollow(
        discussionId: discussion.id,
        follow: targetFollow,
      );
      if (result.isFailure) {
        return false;
      }

      final nextValue = targetFollow ? 1 : 0;
      subscription.value = nextValue;
      return true;
    } finally {
      isFollowUpdating.value = false;
    }
  }

  static const int _pageSize = 10;
  int _offset = 1;
  bool _hasMore = true;
  bool _loading = false;

  Future<void> updateReplySort(ReplySort value) async {
    if (replySort.value == value || _loading) return;
    replySort.value = value;
    isReplyLoading.value = true;
    replyItems.clear();
    newReplyItems.clear();
    _offset = 0;
    _hasMore = true;
    final ok = await _loadReplies(reset: true);
    _finishLoadSafely(
      ok
          ? (_hasMore ? IndicatorResult.success : IndicatorResult.noMore)
          : IndicatorResult.fail,
    );
    _setReplyLoadingSafely(false);
  }

  Future<void> onReplyRefresh() async {
    if (_loading) return;

    replyItems.clear();
    newReplyItems.clear();
    await _loadInitialPosts();
    var ok = firstPost.value != null;
    if (ok && replySort.value != ReplySort.hot) {
      _offset = 0;
      _hasMore = true;
      replyItems.clear();
      ok = await _loadReplies(reset: true);
    }

    _finishRefreshSafely(ok ? IndicatorResult.success : IndicatorResult.fail);

    _finishLoadSafely(
      _hasMore ? IndicatorResult.success : IndicatorResult.noMore,
    );
    _setReplyLoadingSafely(false);
  }

  Future<void> onReplyLoad() async {
    if (replyItems.isEmpty && newReplyItems.isEmpty) {
      isReplyLoading.value = true;
    }

    if (_loading) {
      _finishLoadSafely(IndicatorResult.fail);
      _setReplyLoadingSafely(false);
      return;
    }

    if (!_hasMore) {
      _finishLoadSafely(IndicatorResult.noMore);
      _setReplyLoadingSafely(false);
      return;
    }

    final ok = await _loadReplies();

    _finishLoadSafely(
      ok
          ? (_hasMore ? IndicatorResult.success : IndicatorResult.noMore)
          : IndicatorResult.fail,
    );
    _setReplyLoadingSafely(false);
  }

  Future<bool> _loadReplies({bool reset = false}) async {
    try {
      _loading = true;

      final result = await postRepo.getPostPage(
        discussionId: discussion.id,
        offset: _offset,
        limit: _pageSize,
        sort: switch (replySort.value) {
          ReplySort.hot => PostPageSort.number,
          ReplySort.oldest => PostPageSort.timeAscending,
          ReplySort.newest => PostPageSort.timeDescending,
        },
        cancelToken: _cancelToken,
      );
      if (result.error?.type == RepoErrorType.cancelled) return false;
      final list = result.data;
      if (list == null) {
        LogUtil.error(
          "[PostDetailPage] Response data is empty, maybe no more posts in this discussion",
        );
        return false;
      }

      if (reset) {
        replyItems.clear();
      }

      if (list.isEmpty) {
        _hasMore = false;
        return true;
      }

      final existingIds = <int>{
        ...replyItems.map((e) => e.id),
        ...newReplyItems.map((e) => e.id),
        if (firstPost.value != null) firstPost.value!.id,
      };
      final filtered = list.where((e) => !existingIds.contains(e.id)).toList();

      if (replySort.value == ReplySort.hot && filtered.length > 1) {
        filtered.sort(compareReplyHotness);
      }
      replyItems.addAll(filtered);

      _offset += list.length;
      _hasMore = result.hasMore;

      return true;
    } catch (e, s) {
      LogUtil.errorE("[PostPage] Failed to load replies.", e, s);
      return false;
    } finally {
      _loading = false;
    }
  }

  void _sortRepliesByHotness() {
    if (replySort.value == ReplySort.hot && replyItems.length > 1) {
      replyItems.sort(compareReplyHotness);
    }
  }

  void _handleScroll() {
    if (!scrollController.hasClients) return;
    final next = scrollController.offset >= 900;
    if (showBackToTop.value != next) showBackToTop.value = next;
  }

  Future<void> animateToTop() async {
    if (!scrollController.hasClients) return;
    await scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _finishRefreshSafely(IndicatorResult result) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isClosed) return;
      refreshController.finishRefresh(result);
    });
  }

  void _finishLoadSafely(IndicatorResult result) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isClosed) return;
      refreshController.finishLoad(result);
    });
  }

  void _setReplyLoadingSafely(bool value) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isClosed) return;
      isReplyLoading.value = value;
    });
  }

  Future<void> showAddReplySheet(BuildContext context) async {
    await ReplyUtil.showAddReplySheet(
      context: context,
      discussionId: discussion.id,
      replyTargetTitle: discussion.title,
      newReplyItems: newReplyItems,
      updateWidget: onReplyCreated,
      scrollController: scrollController,
    );
  }

  void onReplyCreated() {
    replyCount.value += 1;
  }

  @override
  void onClose() {
    if (!_cancelToken.isCancelled) {
      _cancelToken.cancel('Post detail closed.');
    }
    refreshController.dispose();
    scrollController.removeListener(_handleScroll);
    scrollController.dispose();
    super.onClose();
  }

  String getId() {
    return discussion.id;
  }
}
