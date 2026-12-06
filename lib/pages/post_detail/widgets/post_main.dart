/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:flutter/material.dart';
import 'package:codegrove/data/model/discussion_summary.dart';
import 'package:codegrove/data/model/posts.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/user/view.dart';
import 'package:codegrove/pages/post_detail/controller.dart';
import 'package:codegrove/pages/post_detail/reply_util.dart';
import 'package:codegrove/pages/post_detail/widgets/flag_reason_sheet.dart';
import 'package:codegrove/pages/post_detail/widgets/post_extension_actions.dart';
import 'package:codegrove/utils/string_util.dart';
import 'package:codegrove/widgets/content_view.dart';
import 'package:codegrove/widgets/shimmer_skeleton.dart';
import 'package:get/get.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/widgets/forum/forum_meta_row.dart';
import 'package:codegrove/widgets/forum/forum_discussion_tags.dart';
import 'package:codegrove/widgets/forum/forum_user_avatar.dart';

class PostMainWidget extends StatelessWidget {
  final DiscussionSummary content;
  final PostPageController controller;

  const PostMainWidget({
    super.key,
    required this.content,
    required this.controller,
  });

  Future<void> _handleReact(BuildContext context, PostInfo post) async {
    final choice = await PostExtensionActions.pickReaction(
      context,
      post: post,
      extensions: controller.extensions,
    );
    if (choice == null) return;
    await controller.reactToPost(post, choice.isEmpty ? null : choice);
  }

  Future<void> _handleFlag(BuildContext context, PostInfo post) async {
    final result = await FlagReasonSheet.show(context);
    if (result == null) return;
    await controller.flagPost(
      post,
      reason: result.reason,
      detail: result.detail,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FUITokens.pagePadding,
        FUITokens.gap6,
        FUITokens.pagePadding,
        FUITokens.gap2,
      ),
      child: FUISurface(
        borderRadius: FUITokens.radiusXl,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    content.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  // Lock notice (flarum-lock)
                  Obx(() {
                    final detail = controller.discussionDetail.value;
                    final locked = detail?.isLocked ?? content.isLocked;
                    if (!locked) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: FUITokens.gap10),
                      child: _LockNotice(
                        canUnlock: detail?.canLock ?? false,
                        busy: controller.isBestAnswerUpdating.value,
                        onToggle: () => controller.setDiscussionLocked(false),
                      ),
                    );
                  }),
                  const SizedBox(height: FUITokens.gap10),
                  // Author info
                  _UserBox(item: content, controller: controller),
                  const SizedBox(height: FUITokens.gap10),
                  // Content
                  _MainContent(item: content, controller: controller),
                  Obx(() {
                    if (controller.tags.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: FUITokens.gap12),
                      child: ForumDiscussionTags(
                        tags: controller.tags
                            .map((tag) => tag.name)
                            .toList(growable: false),
                      ),
                    );
                  }),
                ],
              ),
            ),
            // Divider + action bar
            Obx(() {
              final info = controller.firstPost.value;
              final like = info?.likes ?? -1;
              final canInteract = controller.canUseInteractiveActions;
              if (like == -1) return const SizedBox.shrink();
              final post = info!;
              final detail = controller.discussionDetail.value;
              final extensions = controller.extensions;
              final busy = controller.isPostBusy(post.id);
              final canReact = controller.canReact && post.canReact;
              final canFlag = canInteract && post.canFlag;
              final badges = PostExtensionActions.headerBadges(
                context,
                post,
                showBestAnswer: detail?.hasBestAnswer ?? true,
              );
              final extra = PostExtensionActions.actions(
                context,
                post: post,
                extensions: extensions,
                busy: busy,
                onReact: canReact ? () => _handleReact(context, post) : null,
                onFlag: canFlag ? () => _handleFlag(context, post) : null,
              );
              return Column(
                children: [
                  Container(height: 1, color: colors.border),
                  if (badges.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        FUITokens.gap12,
                        FUITokens.gap10,
                        FUITokens.gap12,
                        0,
                      ),
                      child: Wrap(
                        spacing: FUITokens.gap6,
                        runSpacing: FUITokens.gap6,
                        children: badges,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: FUITokens.gap8,
                      vertical: FUITokens.gap6,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _LikeButton(
                            enabled: canInteract,
                            likeCount: post.likes,
                            isLiked: post.isLiked,
                            onPressed: () async {
                              final r = await ReplyUtil.toggleLikeForPost(post);
                              if (r != null) {
                                controller.updatePost(
                                  post.copyWith(
                                    likes: r.likes,
                                    isLiked: r.isLiked,
                                  ),
                                );
                              }
                            },
                          ),
                          const SizedBox(width: FUITokens.gap8),
                          _FollowButton(controller: controller),
                          for (final action in extra) ...[
                            const SizedBox(width: FUITokens.gap6),
                            action,
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _UserBox extends StatelessWidget {
  const _UserBox({required this.item, required this.controller});
  final DiscussionSummary item;
  final PostPageController controller;
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Obx(() {
      final firstPost = controller.firstPost.value;
      final user = firstPost?.user;
      final userId = firstPost?.userId ?? item.userId;
      final authorName = UserInfo.displayLabel(
        user,
        fallbackId: userId,
        fallback: item.authorName.trim(),
      );
      final avatarUrl = (user?.avatarUrl.trim().isNotEmpty == true)
          ? user!.avatarUrl
          : item.authorAvatar;
      final canOpenUser = userId > 0;
      final viewCount = controller.viewCount.value;

      return GestureDetector(
        onTap: canOpenUser
            ? () => FuiNavigation.openDetail(
                context,
                builder: (_) => UserPage(userId: userId, embedded: true),
              )
            : null,
        child: MouseRegion(
          cursor: canOpenUser
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          child: Row(
            children: [
              ForumUserAvatar(name: authorName, avatarUrl: avatarUrl, size: 40),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      authorName,
                      style: TextStyle(
                        color: canOpenUser
                            ? colors.primary
                            : colors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    ForumMetaRow(
                      items: [
                        ForumMetaItem(
                          icon: FUIIcons.schedule,
                          label: StringUtil.dateTimeToAgoDate(
                            item.lastPostedAt,
                          ),
                        ),
                        if (viewCount >= 0)
                          ForumMetaItem(
                            icon: FUIIcons.visibility,
                            label: StringUtil.numFormat(viewCount),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _MainContent extends StatelessWidget {
  const _MainContent({required this.item, required this.controller});
  final DiscussionSummary item;
  final PostPageController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SelectionArea(
      child: RepaintBoundary(
        child: Obx(() {
          final content = controller.content.value;
          final isLoading = content == l10n.postContentLoadingHtml;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: isLoading
                ? const _MainContentLoadingSkeleton()
                : ContentView(
                    key: ValueKey(content.hashCode),
                    content: content,
                  ),
          );
        }),
      ),
    );
  }
}

class _MainContentLoadingSkeleton extends StatelessWidget {
  const _MainContentLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      key: const ValueKey('main-content-loading'),
      constraints: const BoxConstraints(minHeight: 228),
      child: SkeletonShimmer(
        duration: const Duration(milliseconds: 1350),
        highlightStrength: 0.36,
        builder: (context, palette) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBar(
                decoration: palette.line(),
                widthFactor: 0.92,
                height: 14,
              ),
              const SizedBox(height: 10),
              SkeletonBar(
                decoration: palette.line(),
                widthFactor: 0.88,
                height: 14,
              ),
              const SizedBox(height: 10),
              SkeletonBar(
                decoration: palette.line(),
                widthFactor: 0.95,
                height: 14,
              ),
              const SizedBox(height: 10),
              SkeletonBar(
                decoration: palette.line(),
                widthFactor: 0.66,
                height: 14,
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                height: 110,
                decoration: palette.block(),
              ),
              const SizedBox(height: 16),
              SkeletonBar(
                decoration: palette.line(),
                widthFactor: 0.9,
                height: 14,
              ),
              const SizedBox(height: 10),
              SkeletonBar(
                decoration: palette.line(),
                widthFactor: 0.58,
                height: 14,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LikeButton extends StatefulWidget {
  const _LikeButton({
    required this.enabled,
    required this.likeCount,
    required this.isLiked,
    this.onPressed,
  });
  final bool enabled;
  final int likeCount;
  final bool isLiked;
  final Future<void> Function()? onPressed;

  @override
  State<_LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<_LikeButton> {
  bool _loading = false;

  Future<void> _handlePressed() async {
    if (!widget.enabled || widget.onPressed == null || _loading) return;
    setState(() => _loading = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final liked = widget.isLiked;
    final count = widget.likeCount;
    final label = count > 0
        ? '${AppLocalizations.of(context)!.commonLike}  $count'
        : AppLocalizations.of(context)!.commonLike;
    return FUIButton(
      label: label,
      icon: liked ? ForumIcons.likeFilled : ForumIcons.like,
      variant: liked ? FUIButtonVariant.primary : FUIButtonVariant.secondary,
      small: true,
      loading: _loading,
      onPressed: widget.enabled ? _handlePressed : null,
    );
  }
}

class _FollowButton extends StatelessWidget {
  const _FollowButton({required this.controller});
  final PostPageController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final selected = controller.subscription.value == 1;
      final updating = controller.isFollowUpdating.value;
      final enabled = controller.canUseInteractiveActions;
      return FUIButton(
        label: selected
            ? AppLocalizations.of(context)!.postActionUnfollow
            : AppLocalizations.of(context)!.postActionFollow,
        icon: selected ? ForumIcons.bookmarkFilled : ForumIcons.bookmark,
        variant: selected
            ? FUIButtonVariant.primary
            : FUIButtonVariant.secondary,
        small: true,
        loading: updating,
        onPressed: (!enabled || updating)
            ? null
            : controller.toggleDiscussionFollow,
      );
    });
  }
}

/// 讨论已锁定的提示条（flarum-lock）。有权限的用户可直接在此解锁。
class _LockNotice extends StatelessWidget {
  const _LockNotice({
    required this.canUnlock,
    required this.busy,
    required this.onToggle,
  });

  final bool canUnlock;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FUITokens.gap10,
        vertical: FUITokens.gap8,
      ),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        border: Border.all(color: colors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(ForumIcons.locked, size: 16, color: colors.warning),
          const SizedBox(width: FUITokens.gap8),
          Expanded(
            child: Text(
              l10n.discussionLockedNotice,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (canUnlock) ...[
            const SizedBox(width: FUITokens.gap8),
            FUIButton(
              label: l10n.postActionUnlock,
              icon: ForumIcons.unlocked,
              variant: FUIButtonVariant.ghost,
              small: true,
              loading: busy,
              onPressed: busy ? null : onToggle,
            ),
          ],
        ],
      ),
    );
  }
}
