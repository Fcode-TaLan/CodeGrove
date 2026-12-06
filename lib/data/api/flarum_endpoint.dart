import 'flarum_query.dart';

class DiscussionQueries {
  static const discussionFields = [
    'title',
    'createdAt',
    'lastPostedAt',
    'lastPostNumber',
    'commentCount',
    'participantCount',
    'viewCount',
    'views',
    'viewsCount',
    'isSticky',
    'isStickiest',
    'subscription',
    'user',
    'lastPostedUser',
    'tags',
    'firstPost',
    // fof-best-answer
    'hasBestAnswer',
    'bestAnswerSetAt',
    'canSelectBestAnswer',
    'bestAnswerPost',
    'bestAnswerUser',
    // flarum-lock / flarum-sticky
    'isLocked',
    'canLock',
    'canSticky',
    // flarum-approval
    'isApproved',
    'canApprove',
    // 权限
    'canReply',
    // fof-reactions / fof-upload
    'canSeeReactions',
    'canDownloadFiles',
  ];

  /// 用户基础字段（列表、帖子作者等场景）。
  ///
  /// 认证徽章需要在所有显示用户名的地方展示，所以 `isVerified` /
  /// `verifiedTier` 放在基础集合里；其余扩展字段只在详情接口请求。
  static const userFields = [
    'username',
    'displayName',
    'avatarUrl',
    'avatarSrcset',
    // ramon-verified
    'isVerified',
    'verifiedTier',
  ];

  /// 用户详情字段（个人资料页）。
  static const userDetailFields = [
    ...userFields,
    'joinedAt',
    'joinTime',
    'discussionCount',
    'commentCount',
    'lastSeenAt',
    'bio',
    'email',
    'groups',
    // ramon-verified
    'verifiedNickname',
    'canRequestVerification',
    'hasPendingVerificationRequest',
    // ernestdefoe-calendar
    'calendarBirthday',
    // linkrobins-referral
    'referralCount',
    // ernestdefoe-digest-mail
    'digestFrequency',
    // flarum-nicknames / fof-user-bio 权限
    'canEditNickname',
    'canEditBio',
    'canViewBio',
    'isAvatarLocked',
    'hasUploadedAvatar',
    // fof-best-answer
    'bestAnswerCount',
    // fof-upload
    'fof-upload-uploadCountAll',
    'fof-upload-uploadCountCurrent',
    // ianm-twofactor（仅本人可见）
    'twoFactorEnabled',
    'canDisable2FA',
    'mustEnable2FA',
    'backupCodesRemaining',
  ];

  static const tagFields = [
    'name',
    'description',
    'slug',
    'color',
    'icon',
    'discussionCount',
    'position',
    'lastPostedAt',
    'isChild',
    'canStartDiscussion',
    'canAddToDiscussion',
    'parent',
  ];

  static FlarumQuery feed({
    required String sort,
    required int offset,
    required int limit,
    String? tagSlug,
  }) {
    final query = FlarumQuery()
        .page(offset: offset, limit: limit)
        .sort(sort)
        .include(['user', 'lastPostedUser', 'tags', 'firstPost'])
        .fields('discussions', discussionFields)
        .fields('posts', PostQueries.fields)
        .fields('users', userFields)
        .fields('tags', tagFields);
    if (tagSlug != null && tagSlug.isNotEmpty) {
      query.filter('tag', tagSlug);
    }
    return query;
  }

  static FlarumQuery detailHeader() => FlarumQuery()
      .include(['user', 'lastPostedUser', 'tags', 'bestAnswerUser'])
      .fields('discussions', discussionFields)
      .fields('users', userFields)
      .fields('tags', tagFields);

  static FlarumQuery search({
    required String key,
    required int offset,
    required int limit,
    String? tagSlug,
  }) {
    final value = tagSlug == null || tagSlug.isEmpty
        ? key
        : '${key.trim()} tag:$tagSlug'.trim();
    return feed(sort: '', offset: offset, limit: limit).search(value);
  }
}

class PostQueries {
  static const fields = [
    'number',
    'createdAt',
    'contentType',
    'content',
    'contentHtml',
    'editedAt',
    'likesCount',
    'isLiked',
    'user',
    'discussion',
    // fof-reactions
    'reactionCounts',
    'userReaction',
    'canReact',
    // flarum-approval
    'isApproved',
    'canApprove',
    // flarum-flags
    'canFlag',
    // fof-best-answer
    'canSelectAsBestAnswer',
    'isBestAnswer',
    // flarum-mentions
    'mentionedByCount',
  ];
}
