/*
 * @Author: khfahqp khfahqp@gmail.com
 * @LastEditors: khfahqp khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */

part of '../view.dart';

// ── Identity card ─────────────────────────────────────────────────────────────
// Layout:
//   [Avatar]  DisplayName
//             @username  [groups]
//             🕐 last seen · 📅 joined
//   ─────────────────────────────────
//   12 讨论 · 34 回复  [exp bar if available]
//   ─────────────────────────────────
//   Bio text …                    [edit]

class _UserHeadline extends StatelessWidget {
  const _UserHeadline({required this.controller});

  final UserProfileController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final info = controller.info;
    final l10n = AppLocalizations.of(context)!;
    final avatarUrl = info?.avatarUrl ?? '';
    // 头像 / 昵称 / 简介的编辑入口已统一收口到「设置 → 账号 → 账户信息」页，
    // 个人页只做展示，不再散落铅笔按钮与头像点击编辑。

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Hero(
          tag: 'user-avatar:${info?.id ?? controller.userId}',
          child: AvatarWidget(
            avatarUrl: avatarUrl,
            radius: 28,
            placeholder: StringUtil.getAvatarFirstChar(info?.displayName),
            width: 72,
            height: 72,
          ),
        ),
        const SizedBox(width: FUITokens.gap16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _AdaptiveHeadlineText(
                      text: info?.displayName ?? l10n.userLoading,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FUITokens.gap4),
              Text(
                controller.getUsernameLabel(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              // 认证徽章（ramon-verified）：显示在用户名下方，颜色取档位配置。
              Obx(() {
                final tier = controller.verifiedTier;
                final label = controller.getVerifiedTierLabel();
                if (label.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: FUITokens.gap8),
                  child: _VerifiedBadge(
                    label: label,
                    color: controller.getVerifiedTierColor() ?? colors.primary,
                    description: tier?.description ?? '',
                    showTooltip: controller.extensions.showVerifiedTooltip,
                  ),
                );
              }),
              if (controller.getGroupNames().isNotEmpty) ...[
                const SizedBox(height: FUITokens.gap8),
                _UserGroupsWrap(controller: controller),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// Scales font down if text overflows — keeps single line without ellipsis
// for short names, gracefully shrinks for longer ones.
class _AdaptiveHeadlineText extends StatelessWidget {
  const _AdaptiveHeadlineText({required this.text, required this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? const TextStyle(fontSize: 18);
    final textScaleFactor = MediaQuery.textScalerOf(context).scale(1);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final textDirection = Directionality.of(context);
        final resolvedFontSize = _resolveFontSize(
          text: text,
          style: baseStyle,
          maxWidth: maxWidth,
          textScaleFactor: textScaleFactor,
          textDirection: textDirection,
        );
        return Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: baseStyle.copyWith(fontSize: resolvedFontSize),
        );
      },
    );
  }

  double _resolveFontSize({
    required String text,
    required TextStyle style,
    required double maxWidth,
    required double textScaleFactor,
    required TextDirection textDirection,
  }) {
    final baseFontSize = style.fontSize ?? 18;
    final minFontSize = baseFontSize * 0.72;

    for (double fontSize = baseFontSize; fontSize >= minFontSize; fontSize--) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(fontSize: fontSize),
        ),
        maxLines: 1,
        textDirection: textDirection,
        textScaler: TextScaler.linear(textScaleFactor),
      )..layout(maxWidth: maxWidth);

      if (!painter.didExceedMaxLines) return fontSize;
    }
    return minFontSize;
  }
}

// ── Compact stats row ─────────────────────────────────────────────────────────
// Shows discussion count · reply count inline.
// Exp bar appears on the same surface if available.

class _UserStatsRow extends StatelessWidget {
  const _UserStatsRow({required this.controller});

  final UserProfileController controller;

  @override
  Widget build(BuildContext context) {
    final info = controller.info;
    final l10n = AppLocalizations.of(context)!;
    final showReferral = controller.hasReferralStats;
    final showBestAnswer = controller.hasBestAnswerStats;
    final hasExtra = showReferral || showBestAnswer;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _InlineStat(
                icon: ForumIcons.forum,
                value: StringUtil.numFormat(info?.discussionCount ?? 0),
                label: l10n.userDiscussionCountLabel,
              ),
            ),
            const SizedBox(width: FUITokens.gap10),
            Expanded(
              child: _InlineStat(
                icon: ForumIcons.comments,
                value: StringUtil.numFormat(info?.commentCount ?? 0),
                label: l10n.userCommentCountLabel,
              ),
            ),
          ],
        ),
        if (hasExtra) ...[
          const SizedBox(height: FUITokens.gap10),
          Row(
            children: [
              if (showReferral)
                Expanded(
                  child: _InlineStat(
                    icon: ForumIcons.invite,
                    value: StringUtil.numFormat(info?.referralCount ?? 0),
                    label: l10n.userReferralCountLabel,
                  ),
                ),
              if (showReferral && showBestAnswer)
                const SizedBox(width: FUITokens.gap10),
              if (showBestAnswer)
                Expanded(
                  child: _InlineStat(
                    icon: ForumIcons.bestAnswerFilled,
                    value: StringUtil.numFormat(info?.bestAnswerCount ?? 0),
                    label: l10n.userBestAnswerCountLabel,
                  ),
                ),
              // 只有一项时补一个空位，保持两列对齐。
              if (showReferral != showBestAnswer) ...[
                const SizedBox(width: FUITokens.gap10),
                const Spacer(),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _InlineStat extends StatelessWidget {
  const _InlineStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: BorderRadius.circular(FUITokens.radiusSm),
            ),
            child: Icon(icon, size: FUITokens.iconMd, color: colors.primary),
          ),
          const SizedBox(width: FUITokens.gap10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: FUITokens.gap2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.textTertiary, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Bio card ──────────────────────────────────────────────────────────────────

class _UserBioCard extends StatelessWidget {
  const _UserBioCard({required this.controller});

  final UserProfileController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    // 他人简介受 canViewBio 控制；本人始终可见。
    if (!controller.canViewBio) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                FUIIcons.person,
                size: FUITokens.iconSm,
                color: colors.primary,
              ),
              const SizedBox(width: FUITokens.gap6),
              Expanded(
                child: Text(
                  l10n.userBioPrefix,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap6),
          Text(
            controller.getProfileBio(),
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _UserExpPanel extends StatelessWidget {
  const _UserExpPanel({required this.controller});

  final UserProfileController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: context.colors.surfaceAlt,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
        border: Border.all(color: context.colors.border),
      ),
      child: _UserExpWidget(controller: controller),
    );
  }
}

// ── Summary meta line ─────────────────────────────────────────────────────────

// ── Exp progress ──────────────────────────────────────────────────────────────

class _UserExpWidget extends StatefulWidget {
  const _UserExpWidget({required this.controller});

  final UserProfileController controller;

  @override
  State<_UserExpWidget> createState() => _UserExpWidgetState();
}

class _UserExpWidgetState extends State<_UserExpWidget> {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = widget.controller;
    final progress = controller.getExpPercent();
    final animate = controller.shouldAnimateExp();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              AppLocalizations.of(context)!.userExpLabel,
              style: TextStyle(color: colors.textTertiary, fontSize: 10),
            ),
            const SizedBox(width: FUITokens.gap4),
            Expanded(
              child: Text(
                controller.buildExpString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(FUITokens.radiusFull),
          child: animate
              ? TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: progress),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  onEnd: controller.markExpAnimationPlayed,
                  builder: (context, value, _) =>
                      LinearProgressIndicator(value: value, minHeight: 5),
                )
              : LinearProgressIndicator(value: progress, minHeight: 5),
        ),
      ],
    );
  }
}

// ── Group tags ────────────────────────────────────────────────────────────────

class _UserGroupsWrap extends StatelessWidget {
  const _UserGroupsWrap({required this.controller});

  final UserProfileController controller;

  @override
  Widget build(BuildContext context) {
    final groups = controller.getGroups();
    if (groups.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: FUITokens.gap4,
      runSpacing: FUITokens.gap4,
      children: [
        for (final group in groups) ForumGroupPill(group: group),
      ],
    );
  }
}

// ── Verified badge (ramon-verified) ──────────────────────────────────────────

/// 认证档位徽章：图标 + 档位名，颜色取站长配置的档位色。
///
/// 有描述且站长开启 tooltip 时，长按 / 悬停显示说明。
class _VerifiedBadge extends StatelessWidget {
  const _VerifiedBadge({
    required this.label,
    required this.color,
    required this.description,
    required this.showTooltip,
  });

  final String label;
  final Color color;
  final String description;
  final bool showTooltip;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(FUITokens.radiusFull),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ForumIcons.verifiedFilled, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );

    final tip = description.trim();
    if (!showTooltip || tip.isEmpty) {
      return Align(alignment: Alignment.centerLeft, child: badge);
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Tooltip(message: tip, child: badge),
    );
  }
}
