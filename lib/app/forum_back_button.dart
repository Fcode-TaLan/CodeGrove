/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/l10n/app_localizations.dart';

/// 统一的圆形返回按钮。
///
/// 所有二级及以上页面的左上角都使用这个按钮：圆形底、细边框，
/// 内部始终是一个「<」箭头（[FUIIcons.chevronLeft]，来自自带图标库），
/// 不因所处容器（全屏路由 / 分栏次级面板）而变成「×」。
///
/// 点击行为与 [FuiPageHead] 的默认导航按钮一致：
/// - 处于分栏布局的次级面板时，关闭该面板；
/// - 否则执行 `Navigator.maybePop`。
class ForumBackButton extends StatelessWidget {
  const ForumBackButton({
    super.key,
    this.onPressed,
    this.size = 36,
    this.iconSize = FUITokens.iconMd,
    this.tooltip,
  });

  /// 自定义点击行为；为 null 时调用 [FuiNavigation.closeCurrent]。
  final VoidCallback? onPressed;

  /// 按钮直径。
  final double size;

  /// 箭头图标尺寸。
  final double iconSize;

  /// 长按提示；为 null 时使用本地化的「返回」。
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context);
    final tip = tooltip ?? l10n?.commonActionBack ?? '';

    final button = SizedBox.square(
      dimension: size,
      child: Material(
        color: colors.surface,
        shape: CircleBorder(side: BorderSide(color: colors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed ?? () => FuiNavigation.closeCurrent(context),
          splashColor: colors.surfacePressed,
          highlightColor: colors.surfacePressed,
          hoverColor: colors.surfaceAlt,
          child: Center(
            // chevronLeft 的视觉重心偏左，向右微调 2px 让箭头居中。
            child: Padding(
              padding: const EdgeInsets.only(left: 2),
              child: Icon(
                FUIIcons.chevronLeft,
                size: iconSize,
                color: colors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );

    if (tip.isEmpty) return button;
    return Tooltip(message: tip, child: button);
  }
}
