/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:codegrove/data/model/discussions.dart';
import 'package:codegrove/data/model/messages.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/discussion_repo.dart';
import 'package:codegrove/data/repository/repo_result.dart';
import 'package:codegrove/data/repository/search_repository.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/post_detail/view.dart';
import 'package:codegrove/pages/post_detail/widgets/post_item.dart';
import 'package:codegrove/pages/search/view.dart';
import 'package:codegrove/pages/search_result/controller.dart';
import 'package:codegrove/pages/user/view.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/utils/string_util.dart';
import 'package:codegrove/widgets/forum/forum_user_avatar.dart';
import 'package:codegrove/widgets/forum/forum_user_tile.dart';
import 'package:codegrove/widgets/post_card.dart';
import 'package:codegrove/widgets/post_list_loading_skeleton.dart';
import 'package:codegrove/widgets/shared_notice.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 搜索结果页：综合 / 讨论 / 回复 / 用户 / 信息 五个分区。
///
/// - 「综合」是其余四类各取前几条的混排预览，不支持分页。
/// - 其余分区各自懒加载、独立分页与刷新，互不影响。
/// - 权限 / 登录态问题（用户搜索无权限、私信未登录）显示引导而不是报错。
class SearchResultPage extends StatefulWidget {
  const SearchResultPage({
    super.key,
    required this.keyWord,
    this.embedded = false,
    this.onBack,
    this.onEditSearch,
  });

  final String keyWord;
  final bool embedded;
  final VoidCallback? onBack;
  final VoidCallback? onEditSearch;

  @override
  State<SearchResultPage> createState() => _SearchResultPageState();
}

class _SearchResultPageState extends State<SearchResultPage> {
  late SearchResultController controller;
  late final String _controllerTag;
  late final TextEditingController _keywordController;

  @override
  void initState() {
    super.initState();
    _controllerTag = 'SearchResult:${widget.keyWord}:${widget.embedded}';
    controller = Get.isRegistered<SearchResultController>(tag: _controllerTag)
        ? Get.find<SearchResultController>(tag: _controllerTag)
        : Get.put(
            SearchResultController(keyWord: widget.keyWord),
            tag: _controllerTag,
          );
    _keywordController = TextEditingController(text: widget.keyWord);
  }

  @override
  void dispose() {
    _keywordController.dispose();
    if (Get.isRegistered<SearchResultController>(tag: _controllerTag)) {
      Get.delete<SearchResultController>(tag: _controllerTag);
    }
    super.dispose();
  }

  void _goEdit() {
    if (widget.embedded) {
      widget.onEditSearch?.call();
      return;
    }
    Navigator.of(context).pushReplacement(
      FuiPageRoute(
        builder: (_) => SearchPage(defaultInputSearchWord: widget.keyWord),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;

    final header = Padding(
      padding: ForumLayout.pageHeadPadding,
      child: ForumPageHead(
        title: widget.keyWord,
        subtitle: l10n.searchStartHint,
        onNavigationPressed:
            widget.onBack ?? () => Navigator.of(context).maybePop(),
        actions: [
          FUIIconButton(
            icon: FUIIcons.search,
            variant: FUIIconButtonVariant.ghost,
            onPressed: _goEdit,
          ),
        ],
      ),
    );

    final body = Column(
      children: [
        _SearchSectionTabs(controller: controller),
        Expanded(
          child: Obx(
            () => _SearchSectionBody(
              controller: controller,
              section: controller.currentSection.value,
            ),
          ),
        ),
      ],
    );

    if (widget.embedded) {
      return Column(
        children: [
          header,
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            header,
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── 分区 Tab ───────────────────────────

class _SearchSectionTabs extends StatelessWidget {
  const _SearchSectionTabs({required this.controller});

  final SearchResultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tabs = <(SearchSection, FUIButtonGroupTabItem)>[
      (
        SearchSection.all,
        FUIButtonGroupTabItem(
          icon: FUIIcons.search,
          label: l10n.searchTabAll,
        ),
      ),
      (
        SearchSection.discussions,
        FUIButtonGroupTabItem(
          icon: ForumIcons.forum,
          label: l10n.searchTabDiscussions,
        ),
      ),
      (
        SearchSection.posts,
        FUIButtonGroupTabItem(
          icon: ForumIcons.comments,
          label: l10n.searchTabPosts,
        ),
      ),
      (
        SearchSection.users,
        FUIButtonGroupTabItem(
          icon: ForumIcons.people,
          label: l10n.searchTabUsers,
        ),
      ),
      (
        SearchSection.messages,
        FUIButtonGroupTabItem(
          icon: ForumIcons.mail,
          label: l10n.searchTabMessages,
        ),
      ),
    ];
    return Obx(
      () => FUIButtonGroupTabBar(
        items: [for (final tab in tabs) tab.$2],
        selectedIndex: tabs.indexWhere(
          (tab) => tab.$1 == controller.currentSection.value,
        ),
        onSelected: (index) => controller.selectSection(tabs[index].$1),
        showLabels: true,
        padding: const EdgeInsets.fromLTRB(
          ForumLayout.edge,
          0,
          ForumLayout.edge,
          FUITokens.gap8,
        ),
      ),
    );
  }
}

class _SearchSectionBody extends StatelessWidget {
  const _SearchSectionBody({required this.controller, required this.section});

  final SearchResultController controller;
  final SearchSection section;

  @override
  Widget build(BuildContext context) {
    switch (section) {
      case SearchSection.all:
        return _AllSection(controller: controller);
      case SearchSection.discussions:
        return _DiscussionsSection(controller: controller);
      case SearchSection.posts:
        return _PostsSection(controller: controller);
      case SearchSection.users:
        return _UsersSection(controller: controller);
      case SearchSection.messages:
        return _MessagesSection(controller: controller);
    }
  }
}

// ─────────────────────────── 通用列表骨架 ───────────────────────────

/// 各分区共用的「下拉刷新 + 上拉加载 + 骨架 / 空态 / 错误 / 权限提示」容器。
class _SectionScaffold extends StatelessWidget {
  const _SectionScaffold({
    required this.state,
    required this.onRefresh,
    required this.onLoad,
    required this.itemCount,
    required this.itemBuilder,
    this.emptyEmoji = '🔍',
    this.emptyTitle,
    this.emptyTips,
    this.blockedTitle,
    this.blockedTips,
    this.blockedIsLogin = false,
  });

  final SearchSectionState<Object?> state;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLoad;
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final String emptyEmoji;
  final String? emptyTitle;
  final String? emptyTips;
  final String? blockedTitle;
  final String? blockedTips;
  final bool blockedIsLogin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Obx(() {
      final blocked = state.blocked.value;
      final showSkeleton = state.isInitialLoading.value && state.isEmpty;
      final showError = state.hasError.value && state.isEmpty && !showSkeleton;

      Widget? fill;
      if (showSkeleton) {
        fill = const PostListLoadingSkeleton();
      } else if (blocked != null) {
        fill = blockedIsLogin
            ? NotLoginNotice(
                title: blockedTitle ?? l10n.userNotLoginTitle,
                tipsText: blockedTips ?? l10n.userNotLoginTips,
              )
            : NoticeWidget(
                emoji: '🔒',
                title: blockedTitle ?? l10n.searchSectionUnavailableTitle,
                tips: blockedTips ?? l10n.searchSectionUnavailableTips,
              );
      } else if (showError) {
        fill = NoticeWidget(
          emoji: '😵',
          title: l10n.commonNoticeFetchPostFailed,
          tips: l10n.commonPullToRefreshTips,
        );
      } else if (state.isEmpty && state.loaded) {
        fill = NoticeWidget(
          emoji: emptyEmoji,
          title: emptyTitle ?? l10n.searchResultEmptyTitle,
          tips: emptyTips ?? l10n.searchResultEmptyTips,
        );
      }

      return FUIRefresh(
        controller: state.refreshController,
        onLoad: onLoad,
        onRefresh: onRefresh,
        refreshOnStart: false,
        refreshEnabled: !showSkeleton,
        loadEnabled: !showSkeleton && blocked == null,
        childBuilder: (context, physics) {
          final effectivePhysics = showSkeleton
              ? const NeverScrollableScrollPhysics()
              : physics;
          return CustomScrollView(
            controller: state.scrollController,
            physics: effectivePhysics,
            slivers: [
              if (fill != null)
                SliverFillRemaining(hasScrollBody: false, child: fill)
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    itemBuilder,
                    childCount: itemCount,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          );
        },
      );
    });
  }
}

// ─────────────────────────── 综合 ───────────────────────────

class _AllSection extends StatelessWidget {
  const _AllSection({required this.controller});

  final SearchResultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Obx(() {
      final loading = controller.isAllLoading.value;
      final entries = controller.allEntries;
      final showError = controller.allHasError.value && !loading;

      Widget? fill;
      if (loading) {
        fill = const PostListLoadingSkeleton();
      } else if (showError) {
        fill = NoticeWidget(
          emoji: '😵',
          title: l10n.commonNoticeFetchPostFailed,
          tips: l10n.commonPullToRefreshTips,
        );
      } else if (entries.isEmpty) {
        fill = NoticeWidget(
          emoji: '🔍',
          title: l10n.searchResultEmptyTitle,
          tips: l10n.searchResultEmptyTips,
        );
      }

      return FUIRefresh(
        onRefresh: controller.loadAll,
        refreshOnStart: false,
        loadEnabled: false,
        refreshEnabled: !loading,
        childBuilder: (context, physics) {
          return CustomScrollView(
            physics: loading ? const NeverScrollableScrollPhysics() : physics,
            slivers: [
              if (fill != null)
                SliverFillRemaining(hasScrollBody: false, child: fill)
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _AllEntryTile(entry: entries[index]),
                    childCount: entries.length,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          );
        },
      );
    });
  }
}

class _AllEntryTile extends StatelessWidget {
  const _AllEntryTile({required this.entry});

  final SearchAllEntry entry;

  @override
  Widget build(BuildContext context) {
    final discussion = entry.discussion;
    if (discussion != null) {
      return Padding(
        padding: ForumLayout.listItemPadding,
        child: PostCard(item: discussion),
      );
    }
    final post = entry.post;
    if (post != null) return _PostHitTile(hit: post);
    final user = entry.user;
    if (user != null) return _UserHitTile(user: user);
    return const SizedBox.shrink();
  }
}

// ─────────────────────────── 讨论 ───────────────────────────

class _DiscussionsSection extends StatelessWidget {
  const _DiscussionsSection({required this.controller});

  final SearchResultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = controller.discussions;
    return _SectionScaffold(
      state: state,
      onRefresh: () => controller.onRefresh(SearchSection.discussions),
      onLoad: () => controller.onLoad(SearchSection.discussions),
      itemCount: state.items.length,
      emptyEmoji: '🗒️',
      emptyTitle: l10n.searchDiscussionsEmptyTitle,
      emptyTips: l10n.searchDiscussionsEmptyTips,
      itemBuilder: (context, index) => Padding(
        padding: ForumLayout.listItemPadding,
        child: PostCard(item: state.items[index]),
      ),
    );
  }
}

// ─────────────────────────── 回复 ───────────────────────────

class _PostsSection extends StatelessWidget {
  const _PostsSection({required this.controller});

  final SearchResultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = controller.posts;
    return _SectionScaffold(
      state: state,
      onRefresh: () => controller.onRefresh(SearchSection.posts),
      onLoad: () => controller.onLoad(SearchSection.posts),
      itemCount: state.items.length,
      emptyEmoji: '💬',
      emptyTitle: l10n.searchPostsEmptyTitle,
      emptyTips: l10n.searchPostsEmptyTips,
      itemBuilder: (context, index) =>
          _PostHitTile(hit: state.items[index]),
    );
  }
}

class _PostHitTile extends StatelessWidget {
  const _PostHitTile({required this.hit});

  final PostSearchHit hit;

  Future<void> _openDiscussion(BuildContext context) async {
    final discussionId = hit.post.discussion;
    if (discussionId <= 0) return;
    final repo = getIt<DiscussionRepository>();
    RepoResult<DiscussionDetail>? result;
    try {
      result = await repo.getDiscussionById(discussionId.toString());
    } catch (error, stackTrace) {
      LogUtil.errorE('[SearchResult] open discussion failed', error, stackTrace);
      result = null;
    }
    if (!context.mounted) return;
    final detail = result?.data;
    if (detail == null) {
      SnackbarUtils.showMessage(
        msg: AppLocalizations.of(context)!.commonNoticeFetchPostFailed,
      );
      return;
    }
    FuiNavigation.openDetail(
      context,
      builder: (_) => PostPage(item: detail.toSummary(), embedded: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = hit.discussion?.title ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty)
          _DiscussionHint(title: title, onTap: () => _openDiscussion(context)),
        PostItemWidget(reply: hit.post, isUserPage: true),
      ],
    );
  }
}

/// 回复所属讨论的提示行（与用户页「回复」分区保持一致）。
class _DiscussionHint extends StatelessWidget {
  const _DiscussionHint({required this.title, this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FUITokens.pagePadding,
        FUITokens.gap10,
        FUITokens.pagePadding,
        FUITokens.gap4,
      ),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Row(
          children: [
            Icon(ForumIcons.reply, size: 13, color: colors.textTertiary),
            const SizedBox(width: FUITokens.gap6),
            Text(
              AppLocalizations.of(context)!.userDiscussionHintPrefix,
              style: TextStyle(color: colors.textTertiary, fontSize: 12),
            ),
            const SizedBox(width: FUITokens.gap4),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── 用户 ───────────────────────────

class _UsersSection extends StatelessWidget {
  const _UsersSection({required this.controller});

  final SearchResultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = controller.users;
    final blocked = state.blocked.value;
    final isLoginBlocked = blocked == SearchBlockReason.loginRequired;
    return _SectionScaffold(
      state: state,
      onRefresh: () => controller.onRefresh(SearchSection.users),
      onLoad: () => controller.onLoad(SearchSection.users),
      itemCount: state.items.length,
      emptyEmoji: '👤',
      emptyTitle: l10n.searchUsersEmptyTitle,
      emptyTips: l10n.searchUsersEmptyTips,
      blockedIsLogin: isLoginBlocked,
      blockedTitle: isLoginBlocked
          ? l10n.userNotLoginTitle
          : l10n.searchUsersNoPermissionTitle,
      blockedTips: isLoginBlocked
          ? l10n.userNotLoginTips
          : l10n.searchUsersNoPermissionTips,
      itemBuilder: (context, index) => _UserHitTile(user: state.items[index]),
    );
  }
}

class _UserHitTile extends StatelessWidget {
  const _UserHitTile({required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final name = UserInfo.displayLabel(user);
    final stats = <String>[
      if (user.discussionCount > 0)
        l10n.searchUserDiscussionCount(user.discussionCount),
      if (user.commentCount > 0) l10n.searchUserCommentCount(user.commentCount),
    ];
    return Padding(
      padding: ForumLayout.listItemPadding,
      child: ForumUserTile(
        name: name,
        subtitle: stats.isEmpty ? '@${user.username}' : stats.join(' · '),
        avatar: user.avatarUrl.trim().isEmpty
            ? null
            : NetworkImage(user.avatarUrl),
        onTap: () => FuiNavigation.openDetail(
          context,
          builder: (_) => UserPage(userId: user.id, embedded: true),
        ),
      ),
    );
  }
}

// ─────────────────────────── 信息（私信） ───────────────────────────

class _MessagesSection extends StatelessWidget {
  const _MessagesSection({required this.controller});

  final SearchResultController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = controller.messages;
    final isLoginBlocked =
        state.blocked.value == SearchBlockReason.loginRequired;
    return _SectionScaffold(
      state: state,
      onRefresh: () => controller.onRefresh(SearchSection.messages),
      onLoad: () => controller.onLoad(SearchSection.messages),
      itemCount: state.items.length,
      emptyEmoji: '✉️',
      emptyTitle: l10n.searchMessagesEmptyTitle,
      emptyTips: l10n.searchMessagesEmptyTips,
      blockedIsLogin: isLoginBlocked,
      blockedTitle: isLoginBlocked
          ? l10n.searchMessagesLoginRequiredTitle
          : l10n.searchSectionUnavailableTitle,
      blockedTips: isLoginBlocked
          ? l10n.searchMessagesLoginRequiredTips
          : l10n.searchSectionUnavailableTips,
      itemBuilder: (context, index) => _DialogTile(
        dialog: state.items[index],
        currentUserId: controller.currentUserId,
      ),
    );
  }
}

class _DialogTile extends StatelessWidget {
  const _DialogTile({required this.dialog, this.currentUserId});

  final DialogInfo dialog;
  final int? currentUserId;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final title = dialog.displayTitle(currentUserId: currentUserId);
    final avatarUrl = dialog.avatarUrl(currentUserId: currentUserId);
    final sender = dialog.lastMessageUser;
    final senderName = sender == null ? '' : UserInfo.displayLabel(sender);
    final preview = dialog.lastMessagePreview;
    final subtitleParts = <String>[
      if (preview.isNotEmpty)
        senderName.isEmpty ? preview : '$senderName: $preview',
    ];
    return Padding(
      padding: ForumLayout.listItemPadding,
      child: FUISurface(
        padding: const EdgeInsets.all(FUITokens.gap12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ForumUserAvatar(
              name: title.isEmpty ? '?' : title,
              avatarUrl: avatarUrl,
              size: 40,
            ),
            const SizedBox(width: FUITokens.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title.isEmpty
                              ? AppLocalizations.of(
                                  context,
                                )!.searchDialogUntitled
                              : title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: FUITokens.gap8),
                      Text(
                        StringUtil.dateTimeToAgoDate(dialog.lastMessageAt),
                        style: TextStyle(
                          color: colors.textTertiary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  if (subtitleParts.isNotEmpty) ...[
                    const SizedBox(height: FUITokens.gap4),
                    Text(
                      subtitleParts.first,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (dialog.hasUnread) ...[
                    const SizedBox(height: FUITokens.gap6),
                    FUITag(
                      label: AppLocalizations.of(
                        context,
                      )!.searchDialogUnreadCount(dialog.unreadCount),
                      variant: FUITagVariant.primary,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
