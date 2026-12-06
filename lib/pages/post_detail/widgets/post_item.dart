/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */

import 'package:flutter/material.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/model/posts.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/user/view.dart';
import 'package:codegrove/pages/post_detail/controller.dart';
import 'package:codegrove/pages/post_detail/reply_util.dart';
import 'package:codegrove/pages/post_detail/widgets/flag_reason_sheet.dart';
import 'package:codegrove/pages/post_detail/widgets/post_extension_actions.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/widgets/forum/forum_meta_row.dart';
import 'package:codegrove/widgets/forum/forum_post_card.dart';
import 'package:codegrove/widgets/forum/forum_post_event_tile.dart';
import 'package:codegrove/widgets/content_view.dart';
import 'package:get/get.dart';

class PostItemWidget extends StatefulWidget {
  const PostItemWidget({
    super.key,
    required this.reply,
    this.isUserPage = false,
    this.controllerTag,
  });
  final PostInfo reply;
  final bool isUserPage;
  final String? controllerTag;

  @override
  State<PostItemWidget> createState() => _PostItemWidgetState();
}

class _PostItemWidgetState extends State<PostItemWidget> {
  bool _isLikeSubmitting = false;
  late PostInfo _reply;

  @override
  void initState() {
    super.initState();
    _reply = widget.reply;
  }

  @override
  void didUpdateWidget(covariant PostItemWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reply != widget.reply) _reply = widget.reply;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final canInteract = !widget.isUserPage;
    final controller = canInteract
        ? Get.find<PostPageController>(tag: widget.controllerTag ?? "")
        : null;

    // 有页面控制器时，帖子状态以控制器为准（反应 / 审核 / 采纳后的乐观更新
    // 会立即反映到卡片上）；用户页等无控制器场景退回本地状态。
    if (controller == null) {
      return _buildCard(context, l10n, _reply, null);
    }
    return Obx(() {
      final post = controller.postById(_reply.id) ?? _reply;
      return _buildCard(context, l10n, post, controller);
    });
  }

  Widget _buildCard(
    BuildContext context,
    AppLocalizations l10n,
    PostInfo reply,
    PostPageController? controller,
  ) {
    final user = reply.user;
    final avatarUrl = user?.avatarUrl ?? "";
    final author = UserInfo.displayLabel(user, fallbackId: reply.userId);
    final createdAt = reply.editedAt.isEmpty ? reply.createdAt : reply.editedAt;
    final canInteract = !widget.isUserPage;
    final canOpenUser = canInteract && reply.userId > 0;
    final detail = controller?.discussionDetail.value;
    final extensions = controller?.extensions ?? const ForumExtensionFlags();
    final busy = controller?.isPostBusy(reply.id) ?? false;
    final canReact =
        controller != null && controller.canReact && reply.canReact;
    final canFlag = controller != null && canInteract && reply.canFlag;
    final canApprove = controller != null && canInteract && reply.canApprove;
    final canToggleBestAnswer =
        controller != null &&
        canInteract &&
        detail != null &&
        detail.canSelectBestAnswer &&
        reply.canSelectAsBestAnswer;
    final headerBadges = PostExtensionActions.headerBadges(context, reply);
    final extraActions = controller == null
        ? const <Widget>[]
        : PostExtensionActions.actions(
            context,
            post: reply,
            extensions: extensions,
            busy: busy,
            onReact: canReact
                ? () => _handleReactPressed(controller, reply)
                : null,
            onToggleBestAnswer: canToggleBestAnswer
                ? () => _handleBestAnswerPressed(controller, reply)
                : null,
            onApprove: canApprove
                ? () => _handleApprovePressed(controller, reply)
                : null,
            onFlag: canFlag
                ? () => _handleFlagPressed(controller, reply)
                : null,
          );

    if (reply.event case final event?) {
      return RepaintBoundary(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            FUITokens.pagePadding,
            FUITokens.gap4,
            FUITokens.pagePadding,
            FUITokens.gap4,
          ),
          child: ForumPostEventTile(
            icon: switch (event.type) {
              PostEventType.discussionStickyChanged => ForumIcons.sticky,
              PostEventType.discussionStickiestChanged =>
                ForumIcons.superSticky,
              PostEventType.discussionLockChanged =>
                event.locked ? ForumIcons.locked : ForumIcons.unlocked,
              PostEventType.commentContentUnavailable => FUIIcons.warning,
              PostEventType.unsupported => ForumIcons.code,
            },
            label: switch (event.type) {
              PostEventType.discussionStickyChanged =>
                event.sticky
                    ? l10n.discussionPinnedLabel
                    : l10n.discussionUnpinnedLabel,
              PostEventType.discussionStickiestChanged =>
                event.sticky
                    ? l10n.discussionSuperPinnedLabel
                    : l10n.discussionSuperUnpinnedLabel,
              PostEventType.discussionLockChanged =>
                event.locked
                    ? l10n.discussionLockedLabel
                    : l10n.discussionUnlockedLabel,
              PostEventType.commentContentUnavailable =>
                l10n.postReplyContentUnavailable,
              PostEventType.unsupported => l10n.postEventUnsupported(
                event.sourceType,
              ),
            },
            meta: [
              ForumMetaItem(label: author),
              if (createdAt.isNotEmpty) ForumMetaItem(label: createdAt),
            ],
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FUITokens.pagePadding,
          FUITokens.gap4,
          FUITokens.pagePadding,
          FUITokens.gap4,
        ),
        child: ForumPostCard(
          author: author,
          avatarUrl: avatarUrl,
          meta: [if (createdAt.isNotEmpty) ForumMetaItem(label: createdAt)],
          content: ContentView(content: reply.contentHtml),
          likeCount: reply.likes,
          isLiked: reply.isLiked,
          likeLabel: l10n.commonLike,
          replyLabel: l10n.postActionComment,
          likeLoading: _isLikeSubmitting,
          showReply: canInteract,
          floor: reply.number > 0 ? reply.number : null,
          headerBadges: headerBadges,
          extraActions: extraActions,
          onAuthorTap: canOpenUser
              ? () => FuiNavigation.openDetail(
                  context,
                  builder: (_) =>
                      UserPage(userId: reply.userId, embedded: true),
                )
              : null,
          onLike: canInteract && !_isLikeSubmitting
              ? () => _handleLikePressed(reply, controller)
              : null,
          onReply: canInteract ? () => _handleReplyPressed(context) : null,
        ),
      ),
    );
  }

  Future<void> _handleReactPressed(
    PostPageController controller,
    PostInfo reply,
  ) async {
    final choice = await PostExtensionActions.pickReaction(
      context,
      post: reply,
      extensions: controller.extensions,
    );
    if (choice == null || !mounted) return;
    final latest = controller.postById(reply.id) ?? reply;
    await controller.reactToPost(latest, choice.isEmpty ? null : choice);
  }

  Future<void> _handleBestAnswerPressed(
    PostPageController controller,
    PostInfo reply,
  ) async {
    await controller.toggleBestAnswer(reply);
  }

  Future<void> _handleApprovePressed(
    PostPageController controller,
    PostInfo reply,
  ) async {
    await controller.approvePost(reply);
  }

  Future<void> _handleFlagPressed(
    PostPageController controller,
    PostInfo reply,
  ) async {
    final result = await FlagReasonSheet.show(context);
    if (result == null || !mounted) return;
    await controller.flagPost(
      reply,
      reason: result.reason,
      detail: result.detail,
    );
  }

  Future<void> _handleLikePressed(
    PostInfo reply,
    PostPageController? controller,
  ) async {
    setState(() {
      _isLikeSubmitting = true;
    });

    try {
      final r = await ReplyUtil.toggleLikeForPost(reply);
      if (r != null && mounted) {
        if (controller != null) {
          controller.updatePost(
            (controller.postById(reply.id) ?? reply).copyWith(
              likes: r.likes,
              isLiked: r.isLiked,
            ),
          );
        } else {
          setState(() {
            _reply = _reply.copyWith(likes: r.likes, isLiked: r.isLiked);
          });
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLikeSubmitting = false;
        });
      }
    }
  }

  void _handleReplyPressed(BuildContext context) {
    final controller = Get.find<PostPageController>(
      tag: widget.controllerTag ?? "",
    );
    ReplyUtil.showAddReplySheet2(
      context: context,
      discussionId: controller.getId(),
      pi: _reply,
      newReplyItems: controller.newReplyItems,
      updateWidget: controller.onReplyCreated,
      scrollController: null,
    );
  }
}
