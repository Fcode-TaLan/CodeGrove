/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_back_button.dart';

/// 项目统一的页面头部。
///
/// 布局与 [FuiPageHead] 一致（标题 / 副标题 / 右侧操作），
/// 区别是导航按钮使用 [ForumBackButton]（圆形「<」），
/// 保证所有二级及以上页面的左上角返回按钮外观统一。
///
/// 一级页面（首页 / 更多 / 我的 / 通知 等）传 `showNavigation: false`。
class ForumPageHead extends StatelessWidget {
  const ForumPageHead({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.actions = const [],
    this.showNavigation = true,
    this.onNavigationPressed,
  }) : assert(
         trailing == null || actions.length == 0,
         'Use either trailing or actions, not both.',
       );

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> actions;
  final bool showNavigation;
  final VoidCallback? onNavigationPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final trailingChild =
        trailing ??
        (actions.isEmpty
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: actions));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showNavigation) ...[
          ForumBackButton(onPressed: onNavigationPressed),
          const SizedBox(width: FUITokens.gap8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: FUITokens.gap4),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailingChild != null) ...[
          const SizedBox(width: FUITokens.gap12),
          trailingChild,
        ],
      ],
    );
  }
}
