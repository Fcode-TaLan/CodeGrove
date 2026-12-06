/*
 * @Author: khfahqp khfahqp@gmail.com
 * @LastEditors: khfahqp khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved. 
 */

part of '../view.dart';

class _UserInfoSection extends StatelessWidget {
  const _UserInfoSection({
    required this.controller,
    required this.isAccountPage,
  });

  final UserProfileController controller;
  final bool isAccountPage;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.info == null) {
        return const _UserInfoLoadingState();
      }
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          FUITokens.pagePadding,
          FUITokens.gap6,
          FUITokens.pagePadding,
          MediaQuery.paddingOf(context).bottom + 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isAccountPage)
              Obx(
                () => controller.isLoading.value
                    ? const LinearProgressIndicator()
                    : const SizedBox.shrink(),
              ),
            _UserIdentityCard(
              controller: controller,
              isAccountPage: isAccountPage,
            ),
            const SizedBox(height: FUITokens.gap8),
            _UserDetailsPanel(
              controller: controller,
              isAccountPage: isAccountPage,
            ),
          ],
        ),
      );
    });
  }
}

// ── Identity card ─────────────────────────────────────────────────────────────

class _UserIdentityCard extends StatelessWidget {
  const _UserIdentityCard({
    required this.controller,
    required this.isAccountPage,
  });

  final UserProfileController controller;
  final bool isAccountPage;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final info = controller.info;
      if (controller.isProfileLoading.value && info == null) {
        return const _UserInfoLoadingState();
      }

      return FUISurface(
        key: ValueKey('profile:${info?.id}'),
        padding: EdgeInsets.zero,
        borderRadius: FUITokens.radiusXl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(FUITokens.gap16),
              decoration: BoxDecoration(
                color: context.colors.primarySoft,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(FUITokens.radiusXl),
                ),
              ),
              child: _UserHeadline(controller: controller),
            ),
            Padding(
              padding: const EdgeInsets.all(FUITokens.gap14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _UserBioCard(controller: controller),
                  const SizedBox(height: FUITokens.gap12),
                  _UserStatsRow(controller: controller),
                  if (controller.hasExpData) ...[
                    const SizedBox(height: FUITokens.gap12),
                    _UserExpPanel(controller: controller),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

// ── Details panel: two-column grid ───────────────────────────────────────────

class _UserDetailsPanel extends StatelessWidget {
  const _UserDetailsPanel({
    required this.controller,
    required this.isAccountPage,
  });

  final UserProfileController controller;
  final bool isAccountPage;

  Future<void> _requestVerification(BuildContext context) async {
    await showVerificationRequestFlow(context, controller);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isSelf = isAccountPage || controller.isMe();
    final info = controller.info;
    final tierLabel = controller.getVerifiedTierLabel();
    final birthday = controller.getBirthdayLabel();
    final digest = controller.getDigestFrequencyLabel();
    final uploads = info?.uploadCountAll ?? 0;

    final items = <_DetailItemData>[
      _DetailItemData(
        icon: ForumIcons.badge,
        label: l10n.userFieldId,
        value: controller.getUserIdLabel(),
      ),
      _DetailItemData(
        icon: FUIIcons.person,
        label: l10n.userFieldUsername,
        value: controller.getUsernameLabel(),
      ),
      _DetailItemData(
        icon: Icons.visibility_outlined,
        label: l10n.userFieldLastSeen,
        value: controller.getLastSeenAt(),
      ),
      _DetailItemData(
        icon: Icons.event_available_rounded,
        label: l10n.userFieldJoinedAt,
        value: controller.getRegisterAt(),
      ),
      if (isSelf)
        _DetailItemData(
          icon: Icons.email_outlined,
          label: l10n.userFieldEmail,
          value: controller.getEmailLabel(),
        ),
      // ── 扩展字段 ──
      if (tierLabel.isNotEmpty)
        _DetailItemData(
          icon: ForumIcons.verified,
          label: l10n.userFieldVerified,
          value: tierLabel,
        ),
      if (birthday.isNotEmpty)
        _DetailItemData(
          icon: ForumIcons.birthday,
          label: l10n.userFieldBirthday,
          value: birthday,
        ),
      if (controller.hasUploadStats)
        _DetailItemData(
          icon: ForumIcons.uploadCloud,
          label: l10n.userFieldUploads,
          value: StringUtil.numFormat(uploads),
        ),
      if (isSelf && digest.isNotEmpty)
        _DetailItemData(
          icon: ForumIcons.mail,
          label: l10n.userFieldDigest,
          value: digest,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FUISection(
          title: l10n.userDetailsTitle,
          children: [
            for (final item in items)
              FUITile(
                icon: item.icon,
                title: item.label,
                subtitle: item.value.isEmpty ? '--' : item.value,
                showChevron: false,
              ),
          ],
        ),
        // 认证申请入口（ramon-verified）：仅本人且有权限时显示。
        if (isSelf && (info?.canRequestVerification ?? false))
          Padding(
            padding: const EdgeInsets.only(top: FUITokens.gap12),
            child: _VerificationRequestTile(
              pending: controller.hasPendingVerificationRequest,
              busy: controller.isVerificationRequesting.value,
              onTap: () => _requestVerification(context),
            ),
          ),
      ],
    );
  }
}

/// 认证申请行：有待处理申请时显示状态，否则显示「申请认证」按钮。
class _VerificationRequestTile extends StatelessWidget {
  const _VerificationRequestTile({
    required this.pending,
    required this.busy,
    required this.onTap,
  });

  final bool pending;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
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
          Icon(
            pending ? ForumIcons.pending : ForumIcons.verified,
            size: FUITokens.iconMd,
            color: pending ? colors.warning : colors.primary,
          ),
          const SizedBox(width: FUITokens.gap10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.userVerifyRequestTitle,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pending
                      ? l10n.userVerifyRequestPending
                      : l10n.userVerifyRequestHint,
                  style: TextStyle(color: colors.textTertiary, fontSize: 11),
                ),
              ],
            ),
          ),
          if (!pending) ...[
            const SizedBox(width: FUITokens.gap8),
            FUIButton(
              label: l10n.userVerifyRequestAction,
              variant: FUIButtonVariant.secondary,
              small: true,
              loading: busy,
              onPressed: busy ? null : onTap,
            ),
          ],
        ],
      ),
    );
  }
}

// ── Loading skeleton ──────────────────────────────────────────────────────────

class _UserInfoLoadingState extends StatelessWidget {
  const _UserInfoLoadingState();

  @override
  Widget build(BuildContext context) {
    return SkeletonShimmer(
      duration: const Duration(milliseconds: 1500),
      highlightStrength: 0.24,
      builder: (context, palette) {
        final colors = context.colors;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            FUITokens.pagePadding,
            FUITokens.gap10,
            FUITokens.pagePadding,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Identity card skeleton
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(FUITokens.radiusXl),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(FUITokens.gap14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: palette.block(radius: 22),
                          ),
                          const SizedBox(width: FUITokens.gap12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 140,
                                  height: 18,
                                  decoration: palette.line(radius: 10),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  width: 90,
                                  height: 12,
                                  decoration: palette.line(radius: 8),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: 180,
                                  height: 11,
                                  decoration: palette.line(radius: 8),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: colors.border),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FUITokens.gap14,
                        vertical: FUITokens.gap10,
                      ),
                      child: Row(
                        children: [
                          SkeletonBar(
                            decoration: palette.line(radius: 8),
                            widthFactor: 0.22,
                            height: 28,
                          ),
                          const SizedBox(width: FUITokens.gap12),
                          SkeletonBar(
                            decoration: palette.line(radius: 8),
                            widthFactor: 0.22,
                            height: 28,
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: colors.border),
                    Padding(
                      padding: const EdgeInsets.all(FUITokens.gap10),
                      child: Container(
                        width: double.infinity,
                        height: 48,
                        decoration: BoxDecoration(
                          color: colors.surfaceAlt,
                          borderRadius: BorderRadius.circular(
                            FUITokens.radiusMd,
                          ),
                          border: Border(
                            left: BorderSide(
                              color: colors.primary.withValues(alpha: 0.4),
                              width: 3,
                            ),
                          ),
                        ),
                        padding: const EdgeInsets.all(FUITokens.gap10),
                        child: SkeletonBar(
                          decoration: palette.line(radius: 8),
                          widthFactor: 0.7,
                          height: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: FUITokens.gap10),
              // Details skeleton
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(FUITokens.radiusLg),
                  border: Border.all(color: colors.border),
                ),
                padding: const EdgeInsets.all(FUITokens.gap12),
                child: Column(
                  children: List.generate(2, (row) {
                    return Padding(
                      padding: EdgeInsets.only(bottom: row == 1 ? 0 : 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 16,
                                  height: 16,
                                  decoration: palette.circle(),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SkeletonBar(
                                        decoration: palette.line(radius: 6),
                                        widthFactor: 0.5,
                                        height: 10,
                                      ),
                                      const SizedBox(height: 4),
                                      SkeletonBar(
                                        decoration: palette.line(radius: 6),
                                        widthFactor: 0.7,
                                        height: 12,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 32,
                            color: colors.border,
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 16,
                                  height: 16,
                                  decoration: palette.circle(),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SkeletonBar(
                                        decoration: palette.line(radius: 6),
                                        widthFactor: 0.5,
                                        height: 10,
                                      ),
                                      const SizedBox(height: 4),
                                      SkeletonBar(
                                        decoration: palette.line(radius: 6),
                                        widthFactor: 0.65,
                                        height: 12,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailItemData {
  const _DetailItemData({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;
}
