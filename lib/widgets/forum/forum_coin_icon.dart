/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/utils/fa_icon_mapper.dart';
import 'package:fin_ui/fin_ui.dart';

/// 积分金币图标（Font Awesome `fa-coins` 语义）。
///
/// 积分页余额、商城价格、交易记录等所有表示「积分」的地方统一用它，
/// 保证视觉一致；[size] 控制边长，宽高相等。
///
/// 图标经 [FaIconMapper.resolve] 解析（与服务端下发的
/// `pointSystem.currency_icon` 走同一映射），未命中时回退到
/// Fluent 的 `coin_stack`。
class ForumCoinIcon extends StatelessWidget {
  const ForumCoinIcon({super.key, this.size = 20, this.color});

  /// 余额卡等主视觉位置使用的大号尺寸。
  static const double large = 56;

  /// 列表行内价格 / 交易金额使用的小号尺寸。
  static const double small = 16;

  final double size;

  /// 自定义颜色；为空时使用主题的 warning（金色）。
  final Color? color;

  /// Font Awesome 金币图标名。
  static const String faName = 'fa-coins';

  static const IconData _fallback = FluentIcons.coin_stack_24_filled;

  @override
  Widget build(BuildContext context) {
    final resolved = FaIconMapper.resolve(faName) ?? _fallback;
    return Icon(
      resolved,
      size: size,
      color: color ?? context.colors.warning,
    );
  }
}
