part of '../view.dart';

/// 「交易」分区：与该用户的进行中交易 + 「发起交易」按钮。
///
/// 只在他人主页出现（[UserPageController.canTradeWithUser]）。
/// 数据来自全局 [PointsController]，不单独维护状态；
/// 交易卡片点击打开详情弹层，按钮点击直接向该用户发起交易。
class _UserTradeSection extends StatelessWidget {
  const _UserTradeSection({required this.controller});

  final UserPageController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final points = controller.pointsController;
    if (points == null) {
      return const SizedBox.shrink();
    }
    return Obx(() {
      final userId = controller.userId;
      final me = points.myUserId ?? 0;
      final open = points.openTrades
          .where((t) => t.counterparty(me).id == userId)
          .toList(growable: false);
      final history = points.tradeHistory
          .where((t) => t.counterparty(me).id == userId)
          .toList(growable: false);
      final loading = points.isPending(PointsController.tradesLoadingKey);
      final colors = context.colors;

      return ListView(
        padding: const EdgeInsets.fromLTRB(
          ForumLayout.edge,
          ForumLayout.cardGap,
          ForumLayout.edge,
          80,
        ),
        children: [
          SizedBox(
            width: double.infinity,
            child: FUIButton(
              label: l10n.pointsTradeNew,
              icon: ForumIcons.trade,
              loading: loading,
              onPressed: loading
                  ? null
                  : () => startTradeWithUser(
                      context,
                      controller: points,
                      l10n: l10n,
                      userId: userId,
                    ),
            ),
          ),
          const SizedBox(height: ForumLayout.sectionGap),
          if (open.isEmpty && history.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: FUITokens.gap24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      ForumIcons.trade,
                      size: 40,
                      color: colors.textTertiary,
                    ),
                    const SizedBox(height: FUITokens.gap8),
                    Text(
                      l10n.userTradeEmptyTitle,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: FUITokens.gap4),
                    Text(
                      l10n.userTradeEmptyTips,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (open.isNotEmpty) ...[
            _TradeSectionLabel(text: l10n.pointsTradeOpenSection),
            for (final trade in open)
              Padding(
                padding: const EdgeInsets.only(bottom: ForumLayout.sectionGap),
                child: PointTradeCard(
                  trade: trade,
                  controller: points,
                  l10n: l10n,
                ),
              ),
          ],
          if (history.isNotEmpty) ...[
            _TradeSectionLabel(text: l10n.pointsTradeHistorySection),
            for (final trade in history)
              Padding(
                padding: const EdgeInsets.only(bottom: ForumLayout.sectionGap),
                child: PointTradeCard(
                  trade: trade,
                  controller: points,
                  l10n: l10n,
                ),
              ),
          ],
        ],
      );
    });
  }
}

class _TradeSectionLabel extends StatelessWidget {
  const _TradeSectionLabel({required this.text});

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
