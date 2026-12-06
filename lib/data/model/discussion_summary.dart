/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */

import 'package:flutter/foundation.dart';
import 'package:codegrove/data/model/tags.dart';

@immutable
class DiscussionSummary {
  final String id;
  final String title;
  final String excerpt;

  final String authorAvatar;
  final String authorName;
  final int viewCount;
  final DateTime lastPostedAt;
  final DateTime createdAt;

  final int likeCount;
  final int commentCount;
  final int participantCount;
  final int userId;
  final int subscription;
  final bool isSticky;
  final List<TagInfo> tags;

  /// 是否已锁定（flarum-lock），列表项显示锁图标。
  final bool isLocked;

  /// 是否已有最佳答案（fof-best-answer），列表项显示已解决标记。
  final bool hasBestAnswer;

  /// 是否已审核（flarum-approval），未审核的仅作者/审核员可见。
  final bool isApproved;

  DiscussionSummary({
    required this.id,
    required this.title,
    required this.excerpt,
    required this.lastPostedAt,
    required this.createdAt,
    this.authorAvatar = "",
    this.authorName = "",
    this.viewCount = -1,
    this.likeCount = -1,
    this.commentCount = -1,
    this.participantCount = 0,
    required this.userId,
    required this.subscription,
    this.isSticky = false,
    this.isLocked = false,
    this.hasBestAnswer = false,
    this.isApproved = true,
    List<TagInfo> tags = const <TagInfo>[],
  }) : tags = List.unmodifiable(tags);

  @override
  bool operator ==(Object other) {
    return other is DiscussionSummary &&
        other.id == id &&
        other.title == title &&
        other.excerpt == excerpt &&
        other.authorAvatar == authorAvatar &&
        other.authorName == authorName &&
        other.viewCount == viewCount &&
        other.lastPostedAt == lastPostedAt &&
        other.createdAt == createdAt &&
        other.likeCount == likeCount &&
        other.commentCount == commentCount &&
        other.participantCount == participantCount &&
        other.userId == userId &&
        other.subscription == subscription &&
        other.isSticky == isSticky &&
        other.isLocked == isLocked &&
        other.hasBestAnswer == hasBestAnswer &&
        other.isApproved == isApproved &&
        listEquals(other.tags, tags);
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    excerpt,
    authorAvatar,
    authorName,
    viewCount,
    lastPostedAt,
    createdAt,
    likeCount,
    commentCount,
    participantCount,
    userId,
    subscription,
    isSticky,
    isLocked,
    hasBestAnswer,
    isApproved,
    Object.hashAll(tags),
  );
}
