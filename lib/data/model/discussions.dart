import 'package:flutter/foundation.dart';
import 'package:codegrove/data/json/json_reader.dart';
import 'package:codegrove/data/model/discussion_summary.dart';
import 'package:codegrove/utils/html_utils.dart';

import 'posts.dart';
import 'tags.dart';
import 'users.dart';

const _notProvided = Object();

@immutable
class DiscussionDetail {
  final String id;
  final String title;
  final int commentCount;
  final int participantCount;
  final int views;
  final DateTime createdAt;
  final DateTime lastPostedAt;
  final int lastPostNumber;
  final int firstPostId;
  final UserInfo? user;
  final UserInfo? lastPostedUser;
  final PostInfo? firstPost;
  final List<int> postsIdList;
  final Map<int, PostInfo> posts;
  final Map<int, UserInfo> users;
  final List<TagInfo> tags;
  final int subscription;
  final bool isSticky;
  final bool authorRelationshipLoaded;

  // ── 扩展字段（fof-best-answer / flarum-lock / sticky / approval） ──

  /// 是否已有最佳答案（fof-best-answer）。
  final bool hasBestAnswer;

  /// 最佳答案所在的帖子 id（未设置为 null）。
  final int? bestAnswerPostId;

  /// 采纳最佳答案的用户（通常是楼主或版主）。
  final UserInfo? bestAnswerUser;

  /// 最佳答案设置时间。
  final DateTime? bestAnswerSetAt;

  /// 当前用户是否可以设置最佳答案。
  final bool canSelectBestAnswer;

  /// 是否已锁定（flarum-lock）。锁定后普通用户不能回复。
  final bool isLocked;
  final bool canLock;
  final bool canSticky;

  /// 是否已审核通过（flarum-approval）。
  final bool isApproved;
  final bool canApprove;

  /// 当前用户是否可以回复。
  final bool canReply;

  /// 是否可查看反应（fof-reactions，`fofReactionsAllowAnonymous=false` 时游客为 false）。
  final bool canSeeReactions;

  /// 是否可下载附件（fof-upload）。
  final bool canDownloadFiles;

  DiscussionDetail(
    this.id,
    this.title,
    this.commentCount,
    this.participantCount,
    this.views,
    this.createdAt,
    this.lastPostedAt,
    this.lastPostNumber,
    this.firstPostId,
    this.user,
    this.lastPostedUser,
    this.firstPost,
    List<int> postsIdList,
    Map<int, PostInfo> posts,
    Map<int, UserInfo> users,
    List<TagInfo> tags,
    this.subscription, {
    this.isSticky = false,
    this.authorRelationshipLoaded = true,
    this.hasBestAnswer = false,
    this.bestAnswerPostId,
    this.bestAnswerUser,
    this.bestAnswerSetAt,
    this.canSelectBestAnswer = false,
    this.isLocked = false,
    this.canLock = false,
    this.canSticky = false,
    this.isApproved = true,
    this.canApprove = false,
    this.canReply = true,
    this.canSeeReactions = true,
    this.canDownloadFiles = false,
  }) : postsIdList = List.unmodifiable(postsIdList),
       posts = Map.unmodifiable(posts),
       users = Map.unmodifiable(users),
       tags = List.unmodifiable(tags);

  /// 最佳答案帖子（若已加载到 [posts] 中）。
  PostInfo? get bestAnswerPost =>
      bestAnswerPostId == null ? null : posts[bestAnswerPostId];

  /// 是否有待审核标记。
  bool get isPendingApproval => !isApproved;

  DiscussionDetail copyWith({
    String? id,
    String? title,
    int? commentCount,
    int? participantCount,
    int? views,
    DateTime? createdAt,
    DateTime? lastPostedAt,
    int? lastPostNumber,
    int? firstPostId,
    Object? user = _notProvided,
    Object? lastPostedUser = _notProvided,
    Object? firstPost = _notProvided,
    List<int>? postsIdList,
    Map<int, PostInfo>? posts,
    Map<int, UserInfo>? users,
    List<TagInfo>? tags,
    int? subscription,
    bool? isSticky,
    bool? authorRelationshipLoaded,
    bool? hasBestAnswer,
    Object? bestAnswerPostId = _notProvided,
    Object? bestAnswerUser = _notProvided,
    Object? bestAnswerSetAt = _notProvided,
    bool? canSelectBestAnswer,
    bool? isLocked,
    bool? canLock,
    bool? canSticky,
    bool? isApproved,
    bool? canApprove,
    bool? canReply,
    bool? canSeeReactions,
    bool? canDownloadFiles,
  }) {
    return DiscussionDetail(
      id ?? this.id,
      title ?? this.title,
      commentCount ?? this.commentCount,
      participantCount ?? this.participantCount,
      views ?? this.views,
      createdAt ?? this.createdAt,
      lastPostedAt ?? this.lastPostedAt,
      lastPostNumber ?? this.lastPostNumber,
      firstPostId ?? this.firstPostId,
      identical(user, _notProvided) ? this.user : user as UserInfo?,
      identical(lastPostedUser, _notProvided)
          ? this.lastPostedUser
          : lastPostedUser as UserInfo?,
      identical(firstPost, _notProvided)
          ? this.firstPost
          : firstPost as PostInfo?,
      postsIdList ?? this.postsIdList,
      posts ?? this.posts,
      users ?? this.users,
      tags ?? this.tags,
      subscription ?? this.subscription,
      isSticky: isSticky ?? this.isSticky,
      authorRelationshipLoaded:
          authorRelationshipLoaded ?? this.authorRelationshipLoaded,
      hasBestAnswer: hasBestAnswer ?? this.hasBestAnswer,
      bestAnswerPostId: identical(bestAnswerPostId, _notProvided)
          ? this.bestAnswerPostId
          : bestAnswerPostId as int?,
      bestAnswerUser: identical(bestAnswerUser, _notProvided)
          ? this.bestAnswerUser
          : bestAnswerUser as UserInfo?,
      bestAnswerSetAt: identical(bestAnswerSetAt, _notProvided)
          ? this.bestAnswerSetAt
          : bestAnswerSetAt as DateTime?,
      canSelectBestAnswer: canSelectBestAnswer ?? this.canSelectBestAnswer,
      isLocked: isLocked ?? this.isLocked,
      canLock: canLock ?? this.canLock,
      canSticky: canSticky ?? this.canSticky,
      isApproved: isApproved ?? this.isApproved,
      canApprove: canApprove ?? this.canApprove,
      canReply: canReply ?? this.canReply,
      canSeeReactions: canSeeReactions ?? this.canSeeReactions,
      canDownloadFiles: canDownloadFiles ?? this.canDownloadFiles,
    );
  }

  DiscussionSummary toSummary() {
    final authorId = user?.id ?? 0;
    var excerpt = htmlToPlainText(firstPost?.contentHtml ?? '');
    if (excerpt.length > 80) excerpt = excerpt.substring(0, 80);
    return DiscussionSummary(
      id: id,
      title: title,
      excerpt: excerpt,
      lastPostedAt: lastPostedAt,
      createdAt: createdAt,
      userId: authorId,
      authorName: UserInfo.displayLabel(user, fallbackId: authorId),
      authorAvatar: user?.avatarUrl ?? "",
      commentCount: commentCount,
      viewCount: views,
      participantCount: participantCount,
      tags: tags,
      subscription: subscription,
      isSticky: isSticky,
      isLocked: isLocked,
      hasBestAnswer: hasBestAnswer,
      isApproved: isApproved,
    );
  }

  factory DiscussionDetail.fromMapAndId(Map m, int id) {
    final info = JsonReader(asJsonMap(m));
    final rawViewCount =
        info["viewCount"] ?? info["views"] ?? info["viewsCount"];
    return DiscussionDetail(
      id.toString(),
      info.string("title"),
      info.integer("commentCount"),
      info.integer("participantCount"),
      JsonValue.asInt(rawViewCount, -1),
      info.dateTime("createdAt"),
      info.dateTime("lastPostedAt"),
      info.integer("lastPostNumber"),
      -1,
      null,
      null,
      null,
      [],
      {},
      {},
      [],
      info.json["subscription"] == null
          ? 0
          : info.string("subscription") == "ignore"
          ? 2
          : 1,
      isSticky: info.boolean('isSticky'),
      authorRelationshipLoaded: false,
      hasBestAnswer: info.boolean('hasBestAnswer'),
      bestAnswerPostId: _nullableInt(info['bestAnswerPostId']),
      bestAnswerSetAt: _nullableDate(info['bestAnswerSetAt']),
      canSelectBestAnswer: info.boolean('canSelectBestAnswer'),
      isLocked: info.boolean('isLocked'),
      canLock: info.boolean('canLock'),
      canSticky: info.boolean('canSticky'),
      isApproved: info.boolean('isApproved', true),
      canApprove: info.boolean('canApprove'),
      canReply: info.boolean('canReply', true),
      canSeeReactions: info.boolean('canSeeReactions', true),
      canDownloadFiles: info.boolean('canDownloadFiles'),
    );
  }

  static int? _nullableInt(Object? value) {
    if (value == null) return null;
    final parsed = JsonValue.asInt(value, -1);
    return parsed < 0 ? null : parsed;
  }

  static DateTime? _nullableDate(Object? value) {
    if (value == null) return null;
    final text = value.toString();
    return text.isEmpty ? null : DateTime.tryParse(text);
  }
}
