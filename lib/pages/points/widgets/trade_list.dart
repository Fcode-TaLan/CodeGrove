/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_layout.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/points/controller.dart';
import 'package:codegrove/pages/points/view.dart';
import 'package:codegrove/widgets/avatar.dart';
import 'package:codegrove/widgets/forum/forum_coin_icon.dart';
import 'package:fin_ui/fin_ui.dart';

/// 交易列表：进行中的交易 + 历史记录。
///
/// 「发起交易」入口不在这里：交易必须从对方主页发起（用户主页
/// 「交易」分区），见 [startTradeWithUser]。
class PointsTradeList extends StatelessWidget {
  const PointsTradeList({
    super.key,
    required this.openTrades,
    required this.history,
    required this.controller,
    required this.l10n,
  });

  final List<PointTrade> openTrades;
  final List<PointTrade> history;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (openTrades.isEmpty && history.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: FUITokens.gap24),
            child: Center(
              child: Column(
                children: [
                  Icon(ForumIcons.trade, size: 40, color: colors.textTertiary),
                  const SizedBox(height: FUITokens.gap8),
                  Text(
                    l10n.pointsTradeEmptyTitle,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: FUITokens.gap4),
                  Text(
                    l10n.pointsTradeEmptyTips,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.textTertiary, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        if (openTrades.isNotEmpty) ...[
          _SectionLabel(text: l10n.pointsTradeOpenSection),
          for (final trade in openTrades)
            Padding(
              padding: const EdgeInsets.only(bottom: ForumLayout.sectionGap),
              child: PointTradeCard(
                trade: trade,
                controller: controller,
                l10n: l10n,
              ),
            ),
        ],
        if (history.isNotEmpty) ...[
          _SectionLabel(text: l10n.pointsTradeHistorySection),
          for (final trade in history)
            Padding(
              padding: const EdgeInsets.only(bottom: ForumLayout.sectionGap),
              child: PointTradeCard(
                trade: trade,
                controller: controller,
                l10n: l10n,
              ),
            ),
        ],
      ],
    );
  }
}

/// 向 [userId] 发起交易：创建成功后弹出交易详情弹层。
///
/// 交易入口只在对方用户主页的「交易」分区出现，这里负责
/// 「创建 → 刷新列表 → 打开详情 → 失败提示」的完整流程。
Future<void> startTradeWithUser(
  BuildContext context, {
  required PointsController controller,
  required AppLocalizations l10n,
  required int userId,
}) async {
  final result = await controller.openTrade(userId);
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (result.error != null) {
    messenger?.showSnackBar(
      SnackBar(content: Text(pointErrorMessage(l10n, result.error!))),
    );
    return;
  }
  final tradeId = result.tradeId;
  if (tradeId == null) return;
  final trade = controller.findTrade(tradeId);
  if (trade != null && context.mounted) {
    await showTradeDetailSheet(
      context,
      trade: trade,
      controller: controller,
      l10n: l10n,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FUITokens.gap4,
        FUITokens.gap8,
        FUITokens.gap4,
        FUITokens.gap8,
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 交易卡片
// ═══════════════════════════════════════════════════════════════════════════

class PointTradeCard extends StatelessWidget {
  const PointTradeCard({
    super.key,
    required this.trade,
    required this.controller,
    required this.l10n,
  });

  final PointTrade trade;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final me = controller.myUserId ?? 0;
    final other = trade.counterparty(me);
    final myAccepted = trade.acceptedBy(me);
    final theirAccepted = trade.youAre == PointTradeRole.initiator
        ? trade.recipientAccepted
        : trade.initiatorAccepted;
    final pending = controller.isPending('trade:${trade.id}');

    final (statusLabel, statusVariant) = switch (trade.status) {
      PointTradeStatus.pending => (
        trade.bothAccepted
            ? l10n.pointsTradeStatusBothAccepted
            : myAccepted
            ? l10n.pointsTradeStatusWaitingOther
            : theirAccepted
            ? l10n.pointsTradeStatusYourTurn
            : l10n.pointsTradeStatusPending,
        trade.bothAccepted ? FUITagVariant.success : FUITagVariant.warning,
      ),
      PointTradeStatus.completed => (
        l10n.pointsTradeStatusCompleted,
        FUITagVariant.success,
      ),
      PointTradeStatus.cancelled => (
        l10n.pointsTradeStatusCancelled,
        FUITagVariant.neutral,
      ),
      // 后端返回了未知状态：按待处理展示，避免 UI 崩溃。
      PointTradeStatus.unknown => (
        l10n.pointsTradeStatusPending,
        FUITagVariant.neutral,
      ),
    };

    return FUISurface(
      padding: const EdgeInsets.all(FUITokens.gap12),
      onTap: () => showTradeDetailSheet(
        context,
        trade: trade,
        controller: controller,
        l10n: l10n,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarWidget(
                avatarUrl: other.avatarUrl ?? '',
                radius: 18,
                placeholder: other.label.isEmpty ? '?' : other.label[0],
              ),
              const SizedBox(width: FUITokens.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      other.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      l10n.pointsTradeWith(other.label),
                      style: TextStyle(color: colors.textTertiary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              FUITag(label: statusLabel, variant: statusVariant),
            ],
          ),
          const SizedBox(height: FUITokens.gap12),
          Row(
            children: [
              Expanded(
                child: _OfferSummary(
                  label: l10n.pointsTradeYouGive,
                  points: trade.myPoints(me),
                  itemCount: trade.myItems(me).length,
                ),
              ),
              Icon(ForumIcons.trade, size: 18, color: colors.textTertiary),
              Expanded(
                child: _OfferSummary(
                  label: l10n.pointsTradeYouGet,
                  points: trade.theirPoints(me),
                  itemCount: trade.theirItems(me).length,
                  alignEnd: true,
                ),
              ),
            ],
          ),
          if (trade.isPending) ...[
            const SizedBox(height: FUITokens.gap12),
            Row(
              children: [
                Expanded(
                  child: FUIButton(
                    label: l10n.pointsTradeCancelAction,
                    small: true,
                    variant: FUIButtonVariant.ghost,
                    loading: pending,
                    onPressed: () => _run(context, () => controller.cancelTrade(trade.id)),
                  ),
                ),
                const SizedBox(width: FUITokens.gap8),
                Expanded(
                  child: trade.bothAccepted
                      ? FUIButton(
                          label: l10n.pointsTradeFinalizeAction,
                          small: true,
                          loading: pending,
                          onPressed: () => _run(context, () => controller.finalizeTrade(trade.id)),
                        )
                      : FUIButton(
                          label: myAccepted
                              ? l10n.pointsTradeAcceptedAction
                              : l10n.pointsTradeAcceptAction,
                          small: true,
                          loading: pending,
                          variant: FUIButtonVariant.secondary,
                          onPressed: myAccepted
                              ? null
                              : () => _run(context, () => controller.acceptTrade(trade.id)),
                        ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _run(BuildContext context, Future<String?> Function() action) async {
    final err = await action();
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(err == null ? l10n.pointsTradeActionSuccess : pointErrorMessage(l10n, err)),
      ),
    );
  }
}

class _OfferSummary extends StatelessWidget {
  const _OfferSummary({
    required this.label,
    required this.points,
    required this.itemCount,
    this.alignEnd = false,
  });

  final String label;
  final int points;
  final int itemCount;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final cross = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    return Column(
      crossAxisAlignment: cross,
      children: [
        Text(label, style: TextStyle(color: colors.textTertiary, fontSize: 12)),
        const SizedBox(height: FUITokens.gap2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ForumCoinIcon(size: 14),
            const SizedBox(width: FUITokens.gap4),
            Text(
              '$points',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (itemCount > 0) ...[
              const SizedBox(width: FUITokens.gap8),
              Icon(FluentIcons.backpack_24_regular, size: 14, color: colors.textTertiary),
              const SizedBox(width: FUITokens.gap4),
              Text(
                '$itemCount',
                style: TextStyle(color: colors.textSecondary, fontSize: 13),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 交易详情弹层
// ═══════════════════════════════════════════════════════════════════════════

/// 显示交易详情弹层（双方报价 + 物品列表 + 操作按钮）。
Future<void> showTradeDetailSheet(
  BuildContext context, {
  required PointTrade trade,
  required PointsController controller,
  required AppLocalizations l10n,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _TradeDetailSheet(
      tradeId: trade.id,
      controller: controller,
      l10n: l10n,
    ),
  );
}

class _TradeDetailSheet extends StatelessWidget {
  const _TradeDetailSheet({
    required this.tradeId,
    required this.controller,
    required this.l10n,
  });

  final int tradeId;
  final PointsController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Obx(() {
      final trade = controller.findTrade(tradeId);
      if (trade == null) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(FUITokens.gap24),
            child: Text(
              l10n.pointsTradeNotFound,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
        );
      }
      final me = controller.myUserId ?? 0;
      final other = trade.counterparty(me);
      final myAccepted = trade.acceptedBy(me);
      final pending = controller.isPending('trade:${trade.id}');

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            FUITokens.gap16,
            0,
            FUITokens.gap16,
            FUITokens.gap16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AvatarWidget(
                    avatarUrl: other.avatarUrl ?? '',
                    radius: 20,
                    placeholder: other.label.isEmpty ? '?' : other.label[0],
                  ),
                  const SizedBox(width: FUITokens.gap12),
                  Expanded(
                    child: Text(
                      l10n.pointsTradeDetailTitle(other.label),
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: FUITokens.gap16),
              _SideBlock(
                title: l10n.pointsTradeYouGive,
                points: trade.myPoints(me),
                items: trade.myItems(me),
                catalog: controller.catalog.value,
              ),
              const SizedBox(height: FUITokens.gap12),
              _SideBlock(
                title: l10n.pointsTradeYouGet,
                points: trade.theirPoints(me),
                items: trade.theirItems(me),
                catalog: controller.catalog.value,
              ),
              const SizedBox(height: FUITokens.gap16),
              if (trade.isPending)
                Row(
                  children: [
                    Expanded(
                      child: FUIButton(
                        label: l10n.pointsTradeCancelAction,
                        variant: FUIButtonVariant.ghost,
                        loading: pending,
                        onPressed: () async {
                          await controller.cancelTrade(trade.id);
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    ),
                    const SizedBox(width: FUITokens.gap8),
                    Expanded(
                      child: trade.bothAccepted
                          ? FUIButton(
                              label: l10n.pointsTradeFinalizeAction,
                              loading: pending,
                              onPressed: () async {
                                await controller.finalizeTrade(trade.id);
                                if (context.mounted) Navigator.of(context).pop();
                              },
                            )
                          : FUIButton(
                              label: myAccepted
                                  ? l10n.pointsTradeAcceptedAction
                                  : l10n.pointsTradeAcceptAction,
                              variant: FUIButtonVariant.secondary,
                              loading: pending,
                              onPressed: myAccepted
                                  ? null
                                  : () async {
                                      await controller.acceptTrade(trade.id);
                                      if (context.mounted) Navigator.of(context).pop();
                                    },
                            ),
                    ),
                  ],
                )
              else
                Center(
                  child: Text(
                    trade.isCompleted
                        ? l10n.pointsTradeStatusCompleted
                        : l10n.pointsTradeStatusCancelled,
                    style: TextStyle(color: colors.textTertiary, fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }
}

class _SideBlock extends StatelessWidget {
  const _SideBlock({
    required this.title,
    required this.points,
    required this.items,
    required this.catalog,
  });

  final String title;
  final int points;
  final List<PointTradeItem> items;
  final PointShopCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(FUITokens.gap12),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(FUITokens.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              const ForumCoinIcon(size: 14),
              const SizedBox(width: FUITokens.gap4),
              Text(
                '$points',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: FUITokens.gap8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(top: FUITokens.gap4),
                child: Row(
                  children: [
                    Icon(pointItemTypeIcon(item.itemType), size: 14, color: colors.textTertiary),
                    const SizedBox(width: FUITokens.gap6),
                    Expanded(
                      child: Text(
                        catalog.findItem(item.itemType, item.itemId)?.name ??
                            '#${item.itemId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.textPrimary, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
