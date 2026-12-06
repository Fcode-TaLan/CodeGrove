import 'package:codegrove/data/model/discussions.dart';
import 'package:flutter/foundation.dart';

import 'users.dart';

const _notProvided = Object();

enum PostEventType {
  discussionStickyChanged,
  discussionStickiestChanged,
  discussionLockChanged,
  commentContentUnavailable,
  unsupported,
}

@immutable
class PostEvent {
  const PostEvent.discussionStickyChanged({required bool sticky})
    : type = PostEventType.discussionStickyChanged,
      sourceType = 'discussionStickied',
      active = sticky;

  const PostEvent.unsupported({required this.sourceType})
    : type = PostEventType.unsupported,
      active = false;

  const PostEvent.discussionStickiestChanged({required bool sticky})
    : type = PostEventType.discussionStickiestChanged,
      sourceType = 'discussionStickiest',
      active = sticky;

  const PostEvent.discussionLockChanged({
    required bool locked,
    this.sourceType = 'discussionLocked',
  }) : type = PostEventType.discussionLockChanged,
       active = locked;

  const PostEvent.commentContentUnavailable()
    : type = PostEventType.commentContentUnavailable,
      sourceType = 'comment',
      active = false;

  final PostEventType type;
  final bool active;
  final String sourceType;

  bool get sticky => active;
  bool get locked => active;
}

@immutable
class PostInfo {
  final int id;
  final String createdAt;
  final String contentHtml;
  final String editedAt;
  final int userId;
  final int editedUser;
  final int discussion;
  final int likes;
  final int number;
  final String contentType;
  final bool isLiked;
  final UserInfo? user;
  final PostEvent? event;

  // ── 扩展字段（fof-reactions / fof-best-answer / approval / flags / mentions） ──

  /// 各反应的计数，以 reaction id 为键（fof-reactions）。
  final Map<String, int> reactionCounts;

  /// 当前用户已选的 reaction id，未表态为 null。
  final String? userReaction;
  final bool canReact;

  /// 是否待审核（flarum-approval）。待审核帖对普通用户不可见，仅作者/审核员可见。
  final bool isApproved;
  final bool canApprove;
  final bool canFlag;

  /// 是否可被采纳为最佳答案（fof-best-answer，由服务端按 actor 计算）。
  final bool canSelectAsBestAnswer;

  /// 是否已是最佳答案。
  final bool isBestAnswer;

  /// 提及该帖的回复数（flarum-mentions）。
  final int mentionedByCount;

  const PostInfo(
    this.id,
    this.createdAt,
    this.contentHtml,
    this.editedAt,
    this.userId,
    this.editedUser,
    this.discussion,
    this.likes, {
    this.number = 0,
    this.contentType = 'comment',
    this.isLiked = false,
    this.user,
    this.event,
    this.reactionCounts = const {},
    this.userReaction,
    this.canReact = false,
    this.isApproved = true,
    this.canApprove = false,
    this.canFlag = false,
    this.canSelectAsBestAnswer = false,
    this.isBestAnswer = false,
    this.mentionedByCount = 0,
  });

  /// 反应总数。
  int get reactionTotal => reactionCounts.values.fold(0, (sum, v) => sum + v);

  /// 是否有待审核标记（服务端返回 `isApproved=false`）。
  bool get isPendingApproval => !isApproved;

  PostInfo copyWith({
    int? id,
    String? createdAt,
    String? contentHtml,
    String? editedAt,
    int? userId,
    int? editedUser,
    int? discussion,
    int? likes,
    int? number,
    String? contentType,
    bool? isLiked,
    Object? user = _notProvided,
    Object? event = _notProvided,
    Map<String, int>? reactionCounts,
    Object? userReaction = _notProvided,
    bool? canReact,
    bool? isApproved,
    bool? canApprove,
    bool? canFlag,
    bool? canSelectAsBestAnswer,
    bool? isBestAnswer,
    int? mentionedByCount,
  }) {
    return PostInfo(
      id ?? this.id,
      createdAt ?? this.createdAt,
      contentHtml ?? this.contentHtml,
      editedAt ?? this.editedAt,
      userId ?? this.userId,
      editedUser ?? this.editedUser,
      discussion ?? this.discussion,
      likes ?? this.likes,
      number: number ?? this.number,
      contentType: contentType ?? this.contentType,
      isLiked: isLiked ?? this.isLiked,
      user: identical(user, _notProvided) ? this.user : user as UserInfo?,
      event: identical(event, _notProvided) ? this.event : event as PostEvent?,
      reactionCounts: reactionCounts ?? this.reactionCounts,
      userReaction: identical(userReaction, _notProvided)
          ? this.userReaction
          : userReaction as String?,
      canReact: canReact ?? this.canReact,
      isApproved: isApproved ?? this.isApproved,
      canApprove: canApprove ?? this.canApprove,
      canFlag: canFlag ?? this.canFlag,
      canSelectAsBestAnswer:
          canSelectAsBestAnswer ?? this.canSelectAsBestAnswer,
      isBestAnswer: isBestAnswer ?? this.isBestAnswer,
      mentionedByCount: mentionedByCount ?? this.mentionedByCount,
    );
  }

  /// 应用一次反应操作的结果（乐观更新）。
  ///
  /// [reactionId] 为 null 表示取消反应。返回新的 [PostInfo]。
  PostInfo withReaction(String? reactionId) {
    final counts = Map<String, int>.from(reactionCounts);
    final previous = userReaction;
    if (previous != null && previous.isNotEmpty) {
      final next = (counts[previous] ?? 0) - 1;
      if (next <= 0) {
        counts.remove(previous);
      } else {
        counts[previous] = next;
      }
    }
    if (reactionId != null && reactionId.isNotEmpty) {
      counts[reactionId] = (counts[reactionId] ?? 0) + 1;
    }
    return copyWith(
      reactionCounts: counts,
      userReaction: reactionId == null || reactionId.isEmpty
          ? null
          : reactionId,
    );
  }
}

@immutable
class Posts {
  final Map<int, PostInfo> posts;
  final Map<int, DiscussionDetail> discussions;
  final Map<int, UserInfo> users;
  Posts(
    Map<int, PostInfo> posts,
    Map<int, UserInfo> users,
    Map<int, DiscussionDetail> discussions,
  ) : posts = Map.unmodifiable(posts),
      users = Map.unmodifiable(users),
      discussions = Map.unmodifiable(discussions);
}

/// 回复搜索的一页结果：[posts] 内含命中的回复与 include 的讨论/用户。
@immutable
class PostSearchPage {
  const PostSearchPage({required this.posts, this.nextUrl, this.total});

  final Posts posts;
  final String? nextUrl;
  final int? total;

  bool get hasMore => nextUrl != null && nextUrl!.isNotEmpty;
}
