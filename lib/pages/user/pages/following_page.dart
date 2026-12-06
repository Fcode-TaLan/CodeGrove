part of '../view.dart';

/// 「关注」分区：当前登录用户已关注的讨论列表。
///
/// 点击卡片进入帖子详情；左滑露出删除按钮，点击后弹出确认框，
/// 确认后调用 flarum/subscriptions 取消关注并从列表移除。
class _UserFollowingSection extends StatelessWidget {
  const _UserFollowingSection({required this.controller});

  final UserFollowingController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final items = controller.items;
      final showSkeleton = controller.isLoading.value && items.isEmpty;

      return FUIRefresh(
        controller: controller.refreshController,
        onRefresh: controller.refresh,
        onLoad: controller.loadMore,
        refreshOnStart: false,
        refreshEnabled: !showSkeleton,
        loadEnabled: !showSkeleton,
        childBuilder: (context, physics) {
          final effectivePhysics = showSkeleton
              ? const ClampingScrollPhysics()
              : physics;
          return CustomScrollView(
            controller: controller.scrollController,
            physics: effectivePhysics,
            scrollCacheExtent: const ScrollCacheExtent.pixels(320),
            slivers: [
              if (showSkeleton)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: PostListLoadingSkeleton(minItems: 3, maxItems: 6),
                )
              else if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom + 24,
                    ),
                    child: NoticeWidget(
                      emoji: '⭐',
                      title: AppLocalizations.of(
                        context,
                      )!.userFollowingEmptyTitle,
                      tips: AppLocalizations.of(
                        context,
                      )!.userFollowingEmptyTips,
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final discussion = items[index];
                      return RepaintBoundary(
                        child: _FollowingSwipeTile(
                          key: ValueKey('following-${discussion.id}'),
                          discussion: discussion,
                          controller: controller,
                        ),
                      );
                    },
                    childCount: items.length,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: false,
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

/// 可左滑的关注卡片：滑开后右侧露出红色「取消关注」按钮。
class _FollowingSwipeTile extends StatefulWidget {
  const _FollowingSwipeTile({
    super.key,
    required this.discussion,
    required this.controller,
  });

  final DiscussionSummary discussion;
  final UserFollowingController controller;

  @override
  State<_FollowingSwipeTile> createState() => _FollowingSwipeTileState();
}

class _FollowingSwipeTileState extends State<_FollowingSwipeTile> {
  bool _busy = false;

  Future<void> _confirmUnfollow() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await SharedDialog.showConfirmDialog(
      context,
      title: l10n.userFollowingUnfollowTitle,
      content: l10n.userFollowingUnfollowConfirm(widget.discussion.title),
      confirmText: l10n.userFollowingUnfollowAction,
      variant: SharedDialogVariant.danger,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final error = await widget.controller.unfollow(widget.discussion);
    if (!mounted) return;
    // 成功后该卡片会被移出列表（State 随之销毁），无需再 setState。
    if (error != null) {
      setState(() => _busy = false);
      SnackbarUtils.showError(msg: l10n.userFollowingUnfollowFailed);
    } else {
      SnackbarUtils.showSuccess(msg: l10n.userFollowingUnfollowSuccess);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final discussion = widget.discussion;
    final excerpt = discussion.excerpt.trim();
    final tags = discussion.tags.take(3).map((t) => t.name).toList();

    return Dismissible(
      key: ValueKey('dismiss-${discussion.id}'),
      direction: DismissDirection.endToStart,
      // 确认框决定是否真正移除；这里永远返回 false，由控制器负责增删。
      confirmDismiss: (_) async {
        await _confirmUnfollow();
        return false;
      },
      background: const SizedBox.shrink(),
      secondaryBackground: Container(
        margin: const EdgeInsets.fromLTRB(
          ForumLayout.edge,
          ForumLayout.cardGap,
          ForumLayout.edge,
          ForumLayout.cardGap,
        ),
        decoration: BoxDecoration(
          color: colors.danger,
          borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: FUITokens.gap20),
        child: _busy
            ? SizedBox(
                width: FUITokens.iconMd,
                height: FUITokens.iconMd,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colors.textInverse,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    FluentIcons.star_off_24_regular,
                    size: FUITokens.iconMd,
                    color: colors.textInverse,
                  ),
                  const SizedBox(width: FUITokens.gap6),
                  Text(
                    AppLocalizations.of(context)!.userFollowingUnfollowAction,
                    style: TextStyle(
                      color: colors.textInverse,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ForumLayout.edge,
          ForumLayout.cardGap,
          ForumLayout.edge,
          ForumLayout.cardGap,
        ),
        child: ForumDiscussionTile(
          title: discussion.title,
          excerpt: excerpt.isEmpty ? null : excerpt,
          author: discussion.authorName,
          avatarUrl: discussion.authorAvatar,
          tags: tags,
          meta: [
            ForumMetaItem(
              icon: Icons.schedule_outlined,
              label: StringUtil.dateTimeToAgoDate(discussion.lastPostedAt),
            ),
          ],
          replyCount: discussion.commentCount > 0
              ? discussion.commentCount - 1
              : 0,
          unread: discussion.subscription == 1,
          onTap: () => FuiNavigation.openDetail(
            context,
            builder: (_) => PostPage(item: discussion, embedded: true),
          ),
        ),
      ),
    );
  }
}
