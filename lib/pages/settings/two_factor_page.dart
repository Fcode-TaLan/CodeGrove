/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/two_factor.dart';
import 'package:codegrove/data/model/users.dart';
import 'package:codegrove/data/repository/two_factor_repo.dart';
import 'package:codegrove/data/repository/user_repo.dart';
import 'package:codegrove/di/injector.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/utils/shared_dialog.dart' as shared;
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/widgets/shared_notice.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:codegrove/app/forum_page_head.dart';

/// 两步验证（ianm-twofactor）设置页。
///
/// 入口位于设置页「账号」分区。完整流程：
/// 1. 状态卡：显示已启用 / 未启用、剩余恢复码数量；
/// 2. 启用：扫描二维码 **或** 手动输入密钥 → 输入验证器 6 位动态码校验 →
///    展示一次性恢复码（强提示妥善保管）→ 勾选「我已保存」→ 完成；
/// 3. 停用：二次确认后调用停用接口（无权限时按钮禁用并说明原因）。
///
/// 服务端在 `GET .../qrcode` 时生成并保存 secret，因此只要进入过
/// 「启用」步骤，secret 就已经绑定到账号；用户中途退出不会留下
/// 「半启用」状态（`twoFactorEnabled` 仍为 false），下次进入会拿到新密钥。
class TwoFactorPage extends StatefulWidget {
  const TwoFactorPage({super.key});

  @override
  State<TwoFactorPage> createState() => _TwoFactorPageState();
}

/// 启用流程的步骤。
enum _SetupStep {
  /// 步骤 1：扫码 / 手动添加密钥。
  addKey,

  /// 步骤 2：输入验证器动态码校验。
  verify,

  /// 步骤 3：保存恢复码。
  backupCodes,

  /// 步骤 4：完成。
  done,
}

/// 页面所处的阶段。
///
/// 与 [_SetupStep] 分开维护：[running] 阶段视图由本地步骤驱动，
/// 不受用户资料刷新影响。否则校验成功后 `_refreshUser()` 把
/// `twoFactorEnabled` 刷成 true，`build` 会立刻切到「已启用」提示，
/// 恢复码就再也看不到了（站长强制开启 2FA 的账号尤其明显：
/// 服务端在首次登录时就已把 `twoFactorEnabled` 置为 true）。
enum _SetupPhase {
  /// 未在启用流程中：按 `twoFactorEnabled` 显示状态 / 启用入口。
  idle,

  /// 正在启用流程中（含恢复码展示），视图由 [_SetupStep] 驱动。
  running,

  /// 启用流程已走完，等待用户关闭页面或重新开始。
  finished,
}

class _TwoFactorPageState extends State<TwoFactorPage> {
  final UserRepo _repo = getIt<UserRepo>();

  UserInfo? _user;
  bool _loadingUser = true;

  _SetupStep _step = _SetupStep.addKey;
  _SetupPhase _phase = _SetupPhase.idle;
  TwoFactorSetup? _setup;
  bool _loadingSetup = false;
  TwoFactorErrorKind? _setupError;

  final TextEditingController _codeController = TextEditingController();
  bool _verifying = false;
  String? _codeError;

  List<String> _backupCodes = const [];
  bool _backupCodesSaved = false;

  bool _disabling = false;

  @override
  void initState() {
    super.initState();
    _user = _repo.user;
    _loadingUser = false;
    // 进入页面时刷新一次当前用户，确保 twoFactorEnabled 等字段是最新的。
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshUser());
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  // ─────────────────────────── 数据 ───────────────────────────

  Future<void> _refreshUser() async {
    final ok = await _repo.refreshCurrentUser();
    if (!mounted) return;
    setState(() {
      if (ok) _user = _repo.user;
      _loadingUser = false;
    });
  }

  Future<void> _loadSetup() async {
    final user = _user;
    if (user == null || _loadingSetup) return;
    setState(() {
      _loadingSetup = true;
      _setupError = null;
    });
    final result = await _repo.getTwoFactorSetup(user.id);
    if (!mounted) return;
    setState(() {
      _loadingSetup = false;
      if (result.isSuccess) {
        _setup = result.data;
        _step = _SetupStep.addKey;
        _codeController.clear();
        _codeError = null;
      } else {
        _setup = null;
        _setupError = TwoFactorRepository.classifyError(result.error);
      }
    });
  }

  Future<void> _verify() async {
    final l10n = AppLocalizations.of(context)!;
    final code = _codeController.text.replaceAll(RegExp(r'\s+'), '');
    if (code.isEmpty) {
      setState(() => _codeError = l10n.twoFactorCodeRequired);
      return;
    }
    setState(() {
      _verifying = true;
      _codeError = null;
    });
    final result = await _repo.verifyTwoFactor(code);
    if (!mounted) return;
    if (result.isFailure) {
      final kind = TwoFactorRepository.classifyError(result.error);
      setState(() {
        _verifying = false;
        _codeError = switch (kind) {
          TwoFactorErrorKind.invalidToken => l10n.twoFactorCodeIncorrect,
          TwoFactorErrorKind.network => l10n.twoFactorErrorNetwork,
          TwoFactorErrorKind.unavailable => l10n.twoFactorErrorUnavailable,
          TwoFactorErrorKind.forbidden => l10n.twoFactorErrorForbidden,
          _ => l10n.twoFactorErrorUnknown,
        };
      });
      return;
    }
    final data = result.data!;
    setState(() {
      _verifying = false;
      _backupCodes = data.backupCodes;
      _backupCodesSaved = false;
      _step = _SetupStep.backupCodes;
      // 锁定在启用流程中：随后的用户刷新不得把视图切回「已启用」提示，
      // 否则恢复码会被直接替换掉（强制开启 2FA 的账号必现）。
      _phase = _SetupPhase.running;
    });
    // 启用成功后立即刷新用户资料，让状态卡与「我的」页同步。
    unawaited(_refreshUser());
  }

  Future<void> _disable() async {
    final l10n = AppLocalizations.of(context)!;
    final user = _user;
    if (user == null || _disabling) return;
    final confirmed = await shared.SharedDialog.showConfirmDialog(
      context,
      title: l10n.twoFactorDisableTitle,
      content: l10n.twoFactorDisableContent,
      cancelText: l10n.commonActionCancel,
      confirmText: l10n.twoFactorDisableConfirm,
      variant: shared.SharedDialogVariant.danger,
      icon: ForumIcons.shieldOff,
    );
    if (!confirmed || !mounted) return;
    setState(() => _disabling = true);
    final result = await _repo.disableTwoFactor(user.id);
    if (!mounted) return;
    if (result.isFailure) {
      setState(() => _disabling = false);
      final kind = TwoFactorRepository.classifyError(result.error);
      SnackbarUtils.showError(
        msg: switch (kind) {
          TwoFactorErrorKind.forbidden => l10n.twoFactorDisableForbidden,
          TwoFactorErrorKind.unavailable => l10n.twoFactorErrorUnavailable,
          TwoFactorErrorKind.network => l10n.twoFactorErrorNetwork,
          _ => l10n.twoFactorDisableFailed,
        },
      );
      return;
    }
    setState(() {
      _disabling = false;
      _step = _SetupStep.addKey;
      _phase = _SetupPhase.idle;
      _setup = null;
      _backupCodes = const [];
    });
    SnackbarUtils.showSuccess(msg: l10n.twoFactorDisabled);
    await _refreshUser();
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    SnackbarUtils.showSuccess(msg: message);
  }

  // ─────────────────────────── 视图 ───────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.background,
      body: FUIPage(
        children: [
          ForumPageHead(
            title: l10n.twoFactorTitle,
            subtitle: l10n.twoFactorSubtitle,
          ),
          const SizedBox(height: FUITokens.gap16),
          if (_loadingUser)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_user == null)
            NoticeWidget(
              emoji: '🔐',
              title: l10n.userInvalidAccountTitle,
              tips: l10n.userInvalidAccountTips,
            )
          else ...[
            _StatusCard(
              user: _user!,
              canDisable: _user!.canDisableTwoFactor,
              onDisable: _disabling ? null : _disable,
              disabling: _disabling,
            ),
            const SizedBox(height: FUITokens.gap16),
            ..._buildBody(context),
          ],
        ],
      ),
    );
  }

  /// 页面主体：按 [_phase] 与用户状态决定显示启用流程还是「已启用」提示。
  ///
  /// - [running]：启用流程进行中（含恢复码展示），**只看本地步骤**，
  ///   不受 `twoFactorEnabled` 刷新影响，保证恢复码一定能被看到；
  /// - [idle]：未在流程中。`twoFactorEnabled` 为 true 时显示剩余恢复码提示；
  ///   否则显示启用入口。站长强制开启（`mustEnable2FA`）但尚未绑定密钥的
  ///   账号，服务端可能已把 `twoFactorEnabled` 置为 true，此时若没有任何
  ///   恢复码（`backupCodesRemaining == 0`），仍应允许进入扫码绑定流程。
  List<Widget> _buildBody(BuildContext context) {
    final user = _user!;
    if (_phase == _SetupPhase.running) {
      return [_buildSetupFlow(context)];
    }
    if (_phase == _SetupPhase.finished) {
      return [
        _EnabledTips(remaining: user.backupCodesRemaining),
        const SizedBox(height: FUITokens.gap12),
        _ReconfigureHint(onReconfigure: _restartSetup),
      ];
    }
    final needsBinding =
        user.mustEnableTwoFactor && user.backupCodesRemaining <= 0;
    if (user.twoFactorEnabled && !needsBinding) {
      return [
        _EnabledTips(remaining: user.backupCodesRemaining),
        const SizedBox(height: FUITokens.gap12),
        _ReconfigureHint(onReconfigure: _restartSetup),
      ];
    }
    return [_buildSetupFlow(context)];
  }

  /// 重新开始启用流程（重新生成密钥）。
  void _restartSetup() {
    setState(() {
      _phase = _SetupPhase.idle;
      _step = _SetupStep.addKey;
      _setup = null;
      _setupError = null;
      _backupCodes = const [];
      _backupCodesSaved = false;
      _codeController.clear();
      _codeError = null;
    });
  }

  Widget _buildSetupFlow(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepIndicator(current: _step),
        const SizedBox(height: FUITokens.gap16),
        switch (_step) {
          _SetupStep.addKey => _AddKeyStep(
            setup: _setup,
            loading: _loadingSetup,
            error: _setupError,
            onLoad: _loadSetup,
            onNext: () => setState(() => _step = _SetupStep.verify),
            onCopy: _copy,
          ),
          _SetupStep.verify => _VerifyStep(
            controller: _codeController,
            verifying: _verifying,
            error: _codeError,
            onChanged: () {
              if (_codeError != null) setState(() => _codeError = null);
            },
            onBack: () => setState(() => _step = _SetupStep.addKey),
            onSubmit: _verify,
          ),
          _SetupStep.backupCodes => _BackupCodesStep(
            codes: _backupCodes,
            saved: _backupCodesSaved,
            onSavedChanged: (value) =>
                setState(() => _backupCodesSaved = value),
            onCopyAll: () => _copy(
              _backupCodes.join('\n'),
              l10n.twoFactorBackupCodesCopied,
            ),
            onDone: () => setState(() {
              _step = _SetupStep.done;
              _phase = _SetupPhase.finished;
            }),
          ),
          _SetupStep.done => _DoneStep(
            onFinish: () => FuiNavigation.closeCurrent(context),
          ),
        },
      ],
    );
  }
}

// ─────────────────────────── 状态卡 ───────────────────────────

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.user,
    required this.canDisable,
    required this.onDisable,
    required this.disabling,
  });

  final UserInfo user;
  final bool canDisable;
  final VoidCallback? onDisable;
  final bool disabling;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final enabled = user.twoFactorEnabled;
    final accent = enabled ? colors.success : colors.textTertiary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(FUITokens.gap16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(FUITokens.radiusMd),
                ),
                child: Icon(
                  enabled ? ForumIcons.shieldFilled : ForumIcons.shieldOff,
                  size: FUITokens.iconLg,
                  color: accent,
                ),
              ),
              const SizedBox(width: FUITokens.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      enabled
                          ? l10n.twoFactorStatusEnabled
                          : l10n.twoFactorStatusDisabled,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      enabled
                          ? l10n.twoFactorStatusEnabledHint
                          : l10n.twoFactorStatusDisabledHint,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (enabled) ...[
            const SizedBox(height: FUITokens.gap14),
            FUIButton(
              label: l10n.twoFactorDisableAction,
              icon: ForumIcons.shieldOff,
              variant: FUIButtonVariant.danger,
              fullWidth: true,
              loading: disabling,
              onPressed: canDisable ? onDisable : null,
            ),
            if (!canDisable) ...[
              const SizedBox(height: FUITokens.gap8),
              Text(
                l10n.twoFactorDisableNotAllowed,
                style: TextStyle(
                  color: colors.textTertiary,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// 已启用时的提示：剩余恢复码数量 + 建议重新生成（当前扩展不支持，仅提示）。
class _EnabledTips extends StatelessWidget {
  const _EnabledTips({required this.remaining});

  final int remaining;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final low = remaining <= 2;
    final accent = low ? colors.warning : colors.textTertiary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(FUITokens.gap14),
      decoration: BoxDecoration(
        color: low ? colors.warningSoft : colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: low ? colors.warning : colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            low ? ForumIcons.warning : ForumIcons.backupCodes,
            size: FUITokens.iconMd,
            color: accent,
          ),
          const SizedBox(width: FUITokens.gap10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.twoFactorBackupCodesRemaining(remaining),
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.twoFactorBackupCodesRemainingHint,
                  style: TextStyle(
                    color: colors.textTertiary,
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

/// 已启用时的「重新配置」入口。
///
/// ianm-twofactor 没有单独的「重新生成恢复码」接口，重新走一遍
/// 扫码 → 校验流程即可拿到新密钥和新的一组恢复码。
class _ReconfigureHint extends StatelessWidget {
  const _ReconfigureHint({required this.onReconfigure});

  final VoidCallback onReconfigure;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(FUITokens.gap14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ForumIcons.shieldKey,
            size: FUITokens.iconMd,
            color: colors.textTertiary,
          ),
          const SizedBox(width: FUITokens.gap10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.twoFactorReconfigureTitle,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.twoFactorReconfigureHint,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: FUITokens.gap8),
          FUIButton(
            label: l10n.twoFactorReconfigureAction,
            icon: FUIIcons.refresh,
            small: true,
            variant: FUIButtonVariant.secondary,
            onPressed: onReconfigure,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── 步骤指示器 ───────────────────────────

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.current});

  final _SetupStep current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final steps = <(IconData, String)>[
      (ForumIcons.qrCode, l10n.twoFactorStepAddKey),
      (ForumIcons.key, l10n.twoFactorStepVerify),
      (ForumIcons.backupCodes, l10n.twoFactorStepBackup),
      (ForumIcons.checkmark, l10n.twoFactorStepDone),
    ];
    final currentIndex = current.index;
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: i <= currentIndex
                        ? colors.primary
                        : colors.surfacePressed,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    i < currentIndex ? ForumIcons.checkmark : steps[i].$1,
                    size: FUITokens.iconSm,
                    color: i <= currentIndex
                        ? colors.textInverse
                        : colors.textTertiary,
                  ),
                ),
                const SizedBox(height: FUITokens.gap6),
                Text(
                  steps[i].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: i <= currentIndex
                        ? colors.textPrimary
                        : colors.textTertiary,
                    fontSize: 11,
                    fontWeight: i == currentIndex
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (i != steps.length - 1)
            Container(
              width: 12,
              height: 2,
              margin: const EdgeInsets.only(bottom: 18),
              color: i < currentIndex ? colors.primary : colors.border,
            ),
        ],
      ],
    );
  }
}

// ─────────────────────────── 步骤 1：添加密钥 ───────────────────────────

class _AddKeyStep extends StatelessWidget {
  const _AddKeyStep({
    required this.setup,
    required this.loading,
    required this.error,
    required this.onLoad,
    required this.onNext,
    required this.onCopy,
  });

  final TwoFactorSetup? setup;
  final bool loading;
  final TwoFactorErrorKind? error;
  final VoidCallback onLoad;
  final VoidCallback onNext;
  final Future<void> Function(String text, String message) onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final current = setup;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepCard(
          icon: ForumIcons.qrCode,
          title: l10n.twoFactorAddKeyTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.twoFactorAddKeyIntro,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: FUITokens.gap14),
              if (current == null)
                _buildLoadState(context)
              else ...[
                _buildQrCode(context, current),
                if (current.hasSecret) ...[
                  const SizedBox(height: FUITokens.gap14),
                  _buildSecret(context, current),
                ],
              ],
            ],
          ),
        ),
        if (current != null) ...[
          const SizedBox(height: FUITokens.gap12),
          FUIButton(
            label: l10n.twoFactorAddKeyNext,
            icon: FUIIcons.chevronRight,
            fullWidth: true,
            onPressed: onNext,
          ),
        ],
      ],
    );
  }

  Widget _buildLoadState(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final kind = error;
    if (kind != null) {
      final message = switch (kind) {
        TwoFactorErrorKind.unavailable => l10n.twoFactorErrorUnavailable,
        TwoFactorErrorKind.forbidden => l10n.twoFactorErrorForbidden,
        TwoFactorErrorKind.network => l10n.twoFactorErrorNetwork,
        _ => l10n.twoFactorErrorUnknown,
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                ForumIcons.warning,
                size: FUITokens.iconMd,
                color: colors.danger,
              ),
              const SizedBox(width: FUITokens.gap8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: FUITokens.gap12),
          FUIButton(
            label: l10n.commonActionRefresh,
            icon: FUIIcons.refresh,
            variant: FUIButtonVariant.secondary,
            small: true,
            onPressed: onLoad,
          ),
        ],
      );
    }
    return FUIButton(
      label: l10n.twoFactorAddKeyGenerate,
      icon: ForumIcons.qrCode,
      fullWidth: true,
      onPressed: onLoad,
    );
  }

  Widget _buildQrCode(BuildContext context, TwoFactorSetup setup) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final svg = setup.svgText;
    return Center(
      child: Container(
        width: 220,
        height: 220,
        padding: const EdgeInsets.all(FUITokens.gap12),
        decoration: BoxDecoration(
          // 二维码必须保持白底深色，否则深色主题下无法扫描。
          color: Colors.white,
          borderRadius: BorderRadius.circular(FUITokens.radiusLg),
          border: Border.all(color: colors.border),
        ),
        child: svg == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    ForumIcons.qrCode,
                    size: 48,
                    color: colors.textTertiary,
                  ),
                  const SizedBox(height: FUITokens.gap8),
                  Text(
                    l10n.twoFactorQrUnavailable,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textTertiary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              )
            : SvgPicture.string(svg, fit: BoxFit.contain),
      ),
    );
  }

  Widget _buildSecret(BuildContext context, TwoFactorSetup setup) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.twoFactorSecretLabel,
          style: TextStyle(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: FUITokens.gap4),
        Text(
          l10n.twoFactorSecretHint,
          style: TextStyle(
            color: colors.textTertiary,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: FUITokens.gap8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: FUITokens.gap12,
            vertical: FUITokens.gap10,
          ),
          decoration: BoxDecoration(
            color: colors.surfacePressed,
            borderRadius: BorderRadius.circular(FUITokens.radiusMd),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  setup.formattedSecret,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontFamily: 'monospace',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const SizedBox(width: FUITokens.gap8),
              FUIIconButton(
                icon: ForumIcons.copy,
                tooltip: l10n.commonActionCopy,
                onPressed: () =>
                    onCopy(setup.secret, l10n.twoFactorSecretCopied),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────── 步骤 2：校验动态码 ───────────────────────────

class _VerifyStep extends StatelessWidget {
  const _VerifyStep({
    required this.controller,
    required this.verifying,
    required this.error,
    required this.onChanged,
    required this.onBack,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool verifying;
  final String? error;
  final VoidCallback onChanged;
  final VoidCallback onBack;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return _StepCard(
      icon: ForumIcons.key,
      title: l10n.twoFactorVerifyTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.twoFactorVerifyIntro,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: FUITokens.gap14),
          FUITextField(
            controller: controller,
            label: l10n.twoFactorCodeLabel,
            hintText: l10n.twoFactorCodeHint,
            prefixIcon: ForumIcons.key,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            enabled: !verifying,
            autofillHints: const [AutofillHints.oneTimeCode],
            onChanged: (_) => onChanged(),
            onSubmitted: (_) {
              if (!verifying) onSubmit();
            },
          ),
          if (error != null) ...[
            const SizedBox(height: FUITokens.gap8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  ForumIcons.warning,
                  size: FUITokens.iconSm,
                  color: colors.danger,
                ),
                const SizedBox(width: FUITokens.gap6),
                Expanded(
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: colors.danger,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: FUITokens.gap16),
          Row(
            children: [
              Expanded(
                child: FUIButton(
                  label: l10n.commonActionBack,
                  variant: FUIButtonVariant.secondary,
                  onPressed: verifying ? null : onBack,
                ),
              ),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: FUIButton(
                  label: l10n.twoFactorVerifyAction,
                  loading: verifying,
                  onPressed: onSubmit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── 步骤 3：恢复码 ───────────────────────────

class _BackupCodesStep extends StatelessWidget {
  const _BackupCodesStep({
    required this.codes,
    required this.saved,
    required this.onSavedChanged,
    required this.onCopyAll,
    required this.onDone,
  });

  final List<String> codes;
  final bool saved;
  final ValueChanged<bool> onSavedChanged;
  final VoidCallback onCopyAll;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 强警告：恢复码仅显示一次，丢失后无法找回。
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(FUITokens.gap14),
          decoration: BoxDecoration(
            color: colors.warningSoft,
            borderRadius: BorderRadius.circular(FUITokens.radiusLg),
            border: Border.all(color: colors.warning),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                ForumIcons.warning,
                size: FUITokens.iconMd,
                color: colors.warning,
              ),
              const SizedBox(width: FUITokens.gap10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.twoFactorBackupWarningTitle,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.twoFactorBackupWarningBody,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: FUITokens.gap12),
        _StepCard(
          icon: ForumIcons.backupCodes,
          title: l10n.twoFactorBackupCodesTitle,
          trailing: codes.isEmpty
              ? null
              : FUIIconButton(
                  icon: ForumIcons.copy,
                  tooltip: l10n.twoFactorBackupCodesCopyAll,
                  onPressed: onCopyAll,
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.twoFactorBackupCodesIntro,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: FUITokens.gap12),
              if (codes.isEmpty)
                Text(
                  l10n.twoFactorBackupCodesEmpty,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(FUITokens.gap12),
                  decoration: BoxDecoration(
                    color: colors.surfacePressed,
                    borderRadius: BorderRadius.circular(FUITokens.radiusMd),
                  ),
                  child: SelectableText(
                    codes.join('\n'),
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontFamily: 'monospace',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                      height: 1.8,
                    ),
                  ),
                ),
              const SizedBox(height: FUITokens.gap14),
              // 「我已保存」确认：未勾选时不能完成。
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(FUITokens.radiusMd),
                  onTap: () => onSavedChanged(!saved),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: saved ? colors.primary : colors.surface,
                            borderRadius: BorderRadius.circular(
                              FUITokens.radiusXs,
                            ),
                            border: Border.all(
                              color: saved ? colors.primary : colors.border,
                              width: 1.4,
                            ),
                          ),
                          child: saved
                              ? Icon(
                                  ForumIcons.checkmark,
                                  size: 16,
                                  color: colors.textInverse,
                                )
                              : null,
                        ),
                        const SizedBox(width: FUITokens.gap10),
                        Expanded(
                          child: Text(
                            l10n.twoFactorBackupSavedConfirm,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: FUITokens.gap16),
              FUIButton(
                label: l10n.twoFactorBackupDone,
                icon: ForumIcons.checkmark,
                fullWidth: true,
                onPressed: saved ? onDone : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────── 步骤 4：完成 ───────────────────────────

class _DoneStep extends StatelessWidget {
  const _DoneStep({required this.onFinish});

  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    return _StepCard(
      icon: ForumIcons.shieldFilled,
      title: l10n.twoFactorDoneTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.twoFactorDoneBody,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: FUITokens.gap16),
          FUIButton(
            label: l10n.commonActionClose,
            fullWidth: true,
            onPressed: onFinish,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── 通用卡片 ───────────────────────────

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(FUITokens.gap16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: FUITokens.iconMd, color: colors.primary),
              const SizedBox(width: FUITokens.gap8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: FUITokens.gap12),
          child,
        ],
      ),
    );
  }
}
