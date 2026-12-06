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
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/repository/forum_repo.dart';
import 'package:codegrove/data/repository/user_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/user/controllers/user_profile_controller.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/widgets/shared_notice.dart';

/// 邮件摘要设置页（ernestdefoe-digest-mail）。
///
/// 允许当前用户在站长允许的频率（每天 / 每周 / 每月）中选择，
/// 或关闭摘要。入口在「更多」页的「扩展」分组，仅登录用户可见。
class DigestSettingsPage extends StatefulWidget {
  const DigestSettingsPage({super.key});

  @override
  State<DigestSettingsPage> createState() => _DigestSettingsPageState();
}

class _DigestSettingsPageState extends State<DigestSettingsPage> {
  late final UserProfileController? _profile;

  @override
  void initState() {
    super.initState();
    final repo = getIt<UserRepo>();
    final userId = repo.userId;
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
              title: l10n.moreDigestTitle,
              subtitle: l10n.moreDigestSubtitle,
              showNavigation: true,
            ),
          ),
          Expanded(
            child: Obx(() {
              final extensions =
                  forumRepo.cachedForumInfo?.extensions ??
                  const ForumExtensionFlags();
              final profile = _profile;
              if (profile == null) {
                return NoticeWidget(
                  emoji: '🔒',
                  title: l10n.digestLoginRequiredTitle,
                  tips: l10n.digestLoginRequiredTips,
                );
              }
              // 订阅资料与保存状态变化。
              profile.profile.value;
              profile.isDigestUpdating.value;

              final options = _availableOptions(l10n, extensions);
              if (options.isEmpty) {
                return NoticeWidget(
                  emoji: '📭',
                  title: l10n.digestUnavailableTitle,
                  tips: l10n.digestUnavailableTips,
                );
              }

              final loading = profile.isLoading.value && profile.info == null;
              if (loading) {
                return const Center(child: CircularProgressIndicator());
              }

              final current = profile.info?.digestFrequency.trim() ?? '';
              final busy = profile.isDigestUpdating.value;
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  ForumLayout.edge,
                  FUITokens.gap4,
                  ForumLayout.edge,
                  FUITokens.gap24,
                ),
                children: [
                  _DigestIntroCard(current: current),
                  const SizedBox(height: FUITokens.gap16),
                  FUISection(
                    title: l10n.digestSectionFrequency,
                    children: [
                      for (final option in options)
                        FUISelectionTile(
                          title: option.label,
                          subtitle: option.description,
                          type: FUISelectionType.radio,
                          selected: current == option.value,
                          enabled: !busy,
                          onChanged: (_) => _select(context, option.value),
                        ),
                      FUISelectionTile(
                        title: l10n.digestOptionOff,
                        subtitle: l10n.digestOptionOffDescription,
                        type: FUISelectionType.radio,
                        selected: current.isEmpty,
                        enabled: !busy,
                        onChanged: (_) => _select(context, ''),
                      ),
                    ],
                  ),
                  if (busy) ...[
                    const SizedBox(height: FUITokens.gap12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: FUITokens.gap8),
                        Text(
                          l10n.digestSaving,
                          style: TextStyle(
                            color: context.colors.textTertiary,
                            fontSize: 12,
                          ),
                        ),
                      ],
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

  /// 按站长允许的频率生成选项；顺序固定为 每天 → 每周 → 每月。
  List<_DigestOption> _availableOptions(
    AppLocalizations l10n,
    ForumExtensionFlags extensions,
  ) {
    return [
      if (extensions.digestDaily)
        _DigestOption(
          value: 'daily',
          label: l10n.userDigestDaily,
          description: l10n.digestDailyDescription,
        ),
      if (extensions.digestWeekly)
        _DigestOption(
          value: 'weekly',
          label: l10n.userDigestWeekly,
          description: l10n.digestWeeklyDescription,
        ),
      if (extensions.digestMonthly)
        _DigestOption(
          value: 'monthly',
          label: l10n.userDigestMonthly,
          description: l10n.digestMonthlyDescription,
        ),
    ];
  }

  Future<void> _select(BuildContext context, String value) async {
    final profile = _profile;
    if (profile == null) return;
    final l10n = AppLocalizations.of(context)!;
    final current = profile.info?.digestFrequency.trim() ?? '';
    if (value == current || profile.isDigestUpdating.value) return;
    final ok = await profile.setDigestFrequency(value);
    if (!context.mounted) return;
    if (ok) {
      SnackbarUtils.showSuccess(
        msg: value.isEmpty ? l10n.digestDisabled : l10n.digestSaved,
      );
    } else {
      SnackbarUtils.showError(msg: l10n.digestSaveFailed);
    }
  }
}

class _DigestOption {
  const _DigestOption({
    required this.value,
    required this.label,
    required this.description,
  });

  final String value;
  final String label;
  final String description;
}

// ═══════════════════════════════════════════════════════════════════════════
// 顶部说明卡
// ═══════════════════════════════════════════════════════════════════════════

class _DigestIntroCard extends StatelessWidget {
  const _DigestIntroCard({required this.current});

  /// 当前已选择的频率（空串表示未开启）。
  final String current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final enabled = current.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: enabled ? colors.primarySoft : colors.surfaceAlt,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            enabled ? ForumIcons.mailFilled : ForumIcons.mail,
            size: FUITokens.iconLg,
            color: enabled ? colors.primary : colors.textTertiary,
          ),
          const SizedBox(width: FUITokens.gap10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  enabled ? l10n.digestStatusOn : l10n.digestStatusOff,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: FUITokens.gap4),
                Text(
                  l10n.digestIntroBody,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
