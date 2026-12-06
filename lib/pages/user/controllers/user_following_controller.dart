import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:codegrove/data/model/discussion_summary.dart';
import 'package:codegrove/data/repository/discussion_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/utils/log_util.dart';

/// 「关注」分区：当前登录用户已关注（flarum/subscriptions）的讨论列表。
///
/// 与 [UserTopicsController] 不同，这里不依赖被查看用户的用户名——
/// 关注列表永远属于当前登录账号，所以只在「我的」页（isAccountPage）出现。
class UserFollowingController {
  UserFollowingController();

  static const pageSize = 20;
  final DiscussionRepository discussionRepository =
      getIt<DiscussionRepository>();
  final EasyRefreshController refreshController = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );
  final ScrollController scrollController = ScrollController();
  final RxList<DiscussionSummary> items = <DiscussionSummary>[].obs;
  final RxBool isLoading = false.obs;

  /// 正在取消关注的讨论 id（用于卡片上的 loading 态）。
  final RxSet<String> unfollowing = <String>{}.obs;

  final CancelToken _cancelToken = CancelToken();
  int _offset = 0;
  bool _hasMore = true;
  bool _syncing = false;
  bool _initialized = false;
  bool _disposed = false;

  bool get initialized => _initialized;

  Future<void> initialize() async {
    if (_initialized || isLoading.value) return;
    await _restoreCached();
    await refresh();
  }

  Future<bool> _load() async {
    if (!_hasMore) return true;
    if (_syncing) return false;
    _syncing = true;
    try {
      final result = await discussionRepository.getFollowingDiscussionList(
        offset: _offset,
        limit: pageSize,
      );
      if (result.isFailure) return false;
      final next = result.data ?? const <DiscussionSummary>[];
      if (next.isEmpty) {
        _hasMore = false;
        return true;
      }
      items.addAll(next);
      _offset += next.length;
      _hasMore = result.hasMore;
      return true;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserFollowingController] load failed',
        error,
        stackTrace,
      );
      return false;
    } finally {
      _syncing = false;
    }
  }

  Future<void> refresh() async {
    isLoading.value = true;
    _offset = 0;
    _hasMore = true;
    items.clear();
    final ok = await _load();
    if (ok) {
      refreshController.finishRefresh();
      refreshController.resetFooter();
    } else {
      refreshController.finishRefresh(IndicatorResult.fail);
    }
    _initialized = true;
    isLoading.value = false;
  }

  Future<void> loadMore() async {
    if (items.isEmpty) isLoading.value = true;
    if (!_hasMore) {
      refreshController.finishLoad(IndicatorResult.noMore);
      isLoading.value = false;
      return;
    }
    final ok = await _load();
    refreshController.finishLoad(
      !ok
          ? IndicatorResult.fail
          : _hasMore
          ? IndicatorResult.success
          : IndicatorResult.noMore,
    );
    isLoading.value = false;
  }

  Future<void> _restoreCached() async {
    final cached = await discussionRepository.getCachedFollowingDiscussionList(
      offset: 0,
      limit: pageSize,
    );
    if (cached.isEmpty || _disposed) return;
    items.assignAll(cached);
    _offset = cached.length;
    _hasMore = cached.length >= pageSize;
    isLoading.value = false;
  }

  /// 取消关注一条讨论：先乐观地从列表移除，失败再放回原位。
  ///
  /// 返回 `null` 表示成功，否则为可直接展示的错误信息。
  Future<String?> unfollow(DiscussionSummary item) async {
    final index = items.indexWhere((e) => e.id == item.id);
    if (index < 0) return null;
    unfollowing.add(item.id);
    items.removeAt(index);
    if (_offset > 0) _offset--;
    try {
      final result = await discussionRepository.setDiscussionFollow(
        discussionId: item.id,
        follow: false,
      );
      if (result.isFailure) {
        _reinsert(item, index);
        return result.error?.message ?? 'Unfollow failed';
      }
      return null;
    } catch (error, stackTrace) {
      LogUtil.errorE(
        '[UserFollowingController] unfollow ${item.id} failed',
        error,
        stackTrace,
      );
      _reinsert(item, index);
      return error.toString();
    } finally {
      unfollowing.remove(item.id);
    }
  }

  void _reinsert(DiscussionSummary item, int index) {
    if (_disposed) return;
    final safeIndex = index.clamp(0, items.length);
    items.insert(safeIndex, item);
    _offset++;
  }

  void dispose() {
    _disposed = true;
    if (!_cancelToken.isCancelled) {
      _cancelToken.cancel('User following closed.');
    }
    scrollController.dispose();
    refreshController.dispose();
  }
}
