/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'dart:async';

import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/user_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/calendar/widgets/calendar_colors.dart';
import 'package:codegrove/pages/user/controllers/user_profile_controller.dart';
import 'package:codegrove/widgets/forum/verification_request_dialog.dart';
import 'package:codegrove/widgets/shared_notice.dart';

/// 认证说明页（ramon-verified）。
///
/// 展示站长配置的全部认证档位（名称 / 颜色 / 说明 / 徽章），
/// 当前用户已获得的档位会高亮；本人且有权限时提供「申请认证」入口。
/// 入口在「更多」页的「扩展」分组。
class VerifiedInfoPage extends StatefulWidget {
  const VerifiedInfoPage({super.key});

  @override
  State<VerifiedInfoPage> createState() => _VerifiedInfoPageState();
}

class _VerifiedInfoPageState extends State<VerifiedInfoPage> {
  late final UserProfileController? _profile;

  @override
  void initState() {
    super.initState();
    final repo = getIt<UserRepo>();
    final userId = repo.userId;
    // 未登录时没有自己的资料控制器；页面仍可浏览档位说明。
    _profile = repo.isLogin && userId > 0
        ? UserProfileController(userId: userId)
        : null;
    final profile = _profile;
    if (profile != null) {
      unawaited(profile.load());
    }
  }

  @override
  void dispose() {
    _profile?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final forumRepo = getIt<ForumRepository>();
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Column(
        children: [
          Padding(
            padding: ForumLayout.pageHeadPadding,
            child: ForumPageHead(
              title: l10n.moreVerifiedTitle,
              subtitle: l10n.moreVerifiedSubtitle,
              showNavigation: true,
            ),
          ),
          Expanded(
            child: Obx(() {
              // 订阅论坛信息变化（档位列表）与本人资料变化（申请状态）。
              final extensions =
                  forumRepo.cachedForumInfo?.extensions ??
                  const ForumExtensionFlags();
              final profile = _profile;
              if (profile != null) {
                profile.profile.value;
                profile.isVerificationRequesting.value;
              }
              final tiers = extensions.verifiedTiers;
              if (tiers.isEmpty) {
                return NoticeWidget(
                  emoji: '🏅',
                  title: l10n.verifiedEmptyTitle,
                  tips: l10n.verifiedEmptyTips,
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  ForumLayout.edge,
                  FUITokens.gap4,
                  ForumLayout.edge,
                  FUITokens.gap24,
                ),
                children: [
                  _VerifiedIntroCard(
                    tierCount: tiers.length,
                    showTooltip: extensions.showVerifiedTooltip,
                  ),
                  const SizedBox(height: FUITokens.gap12),
                  for (final tier in tiers) ...[
                    _VerifiedTierCard(
                      tier: tier,
                      isCurrent: _isCurrentTier(tier),
                    ),
                    const SizedBox(height: FUITokens.gap8),
                  ],
                  if (profile != null) ...[
                    const SizedBox(height: FUITokens.gap4),
                    _VerifiedRequestSection(
                      profile: profile,
                      onRequest: () => _requestVerification(context),
                    ),
                  ],
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  bool _isCurrentTier(VerifiedTier tier) {
    final info = _profile?.info;
    if (info == null || !info.hasVerifiedBadge) return false;
    return info.verifiedTier == tier.id;
  }

  Future<void> _requestVerification(BuildContext context) async {
    final profile = _profile;
    if (profile == null) return;
    await showVerificationRequestFlow(context, profile);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 顶部说明卡
// ═══════════════════════════════════════════════════════════════════════════

class _VerifiedIntroCard extends StatelessWidget {
  const _VerifiedIntroCard({
    required this.tierCount,
    required this.showTooltip,
  });

  final int tierCount;
  final bool showTooltip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: colors.primarySoft,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ForumIcons.verifiedFilled,
            size: FUITokens.iconLg,
            color: colors.primary,
          ),
          const SizedBox(width: FUITokens.gap10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.verifiedIntroTitle,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: FUITokens.gap4),
                Text(
                  l10n.verifiedIntroBody(tierCount),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                if (showTooltip) ...[
                  const SizedBox(height: FUITokens.gap4),
                  Text(
                    l10n.verifiedIntroTooltipHint,
                    style: TextStyle(
                      color: colors.textTertiary,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 档位卡
// ═══════════════════════════════════════════════════════════════════════════

class _VerifiedTierCard extends StatelessWidget {
  const _VerifiedTierCard({required this.tier, required this.isCurrent});

  final VerifiedTier tier;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final accent = CalendarColors.parseHex(tier.color) ?? colors.primary;
    final label = tier.label.trim().isEmpty ? tier.id : tier.label.trim();
    final description = tier.description.trim();

    return Container(
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(
          color: isCurrent ? accent.withValues(alpha: 0.6) : colors.border,
          width: isCurrent ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(FUITokens.radiusSm),
                ),
                child: Icon(
                  ForumIcons.verifiedFilled,
                  size: FUITokens.iconMd,
                  color: accent,
                ),
              ),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (tier.badgeEnabled) ...[
                      const SizedBox(height: 2),
                      Text(
                        l10n.verifiedTierBadgeEnabled,
                        style: TextStyle(
                          color: colors.textTertiary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isCurrent)
                FUITag(
                  label: l10n.verifiedTierCurrent,
                  icon: ForumIcons.verified,
                  variant: FUITagVariant.primary,
                ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: FUITokens.gap10),
            Text(
              description,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
          if (tier.learnMoreUrl.trim().isNotEmpty) ...[
            const SizedBox(height: FUITokens.gap8),
            Align(
              alignment: Alignment.centerLeft,
              child: FUIButton(
                label: l10n.verifiedLearnMore,
                icon: FUIIcons.open,
                variant: FUIButtonVariant.ghost,
                small: true,
                onPressed: () => _openLearnMore(tier.learnMoreUrl),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openLearnMore(String url) async {
    final target = url.trim();
    if (target.isEmpty) return;
    try {
      await launchUrlString(target, mode: LaunchMode.externalApplication);
    } catch (_) {
      // 链接无法打开时静默处理，避免打断浏览。
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 申请区
// ═══════════════════════════════════════════════════════════════════════════

class _VerifiedRequestSection extends StatelessWidget {
  const _VerifiedRequestSection({
    required this.profile,
    required this.onRequest,
  });

  final UserProfileController profile;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final info = profile.info;
    final canRequest = info?.canRequestVerification ?? false;
    final pending = info?.hasPendingVerificationRequest ?? false;
    final busy = profile.isVerificationRequesting.value;

    // 没有申请权限且没有待处理申请时不显示该区块。
    if (!canRequest && !pending) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                pending ? ForumIcons.pending : ForumIcons.verified,
                size: FUITokens.iconMd,
                color: pending ? colors.warning : colors.primary,
              ),
              const SizedBox(width: FUITokens.gap8),
              Expanded(
                child: Text(
                  l10n.userVerifyRequestTitle,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap6),
          Text(
            pending
                ? l10n.userVerifyRequestPending
                : l10n.userVerifyRequestHint,
            style: TextStyle(
              color: colors.textTertiary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (!pending) ...[
            const SizedBox(height: FUITokens.gap10),
            FUIButton(
              label: l10n.userVerifyRequestAction,
              icon: ForumIcons.verified,
              variant: FUIButtonVariant.secondary,
              small: true,
              loading: busy,
              onPressed: busy ? null : onRequest,
            ),
          ],
        ],
      ),
    );
  }
}
