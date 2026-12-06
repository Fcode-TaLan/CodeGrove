/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';

/// 日历相关的颜色工具。
abstract final class CalendarColors {
  const CalendarColors._();

  /// 解析服务端返回的十六进制颜色（`#1d9bf0` / `1d9bf0` / `#f80`）。
  ///
  /// 无法解析时返回 null，调用方应回退到主题色。
  static Color? parseHex(String? raw) {
    if (raw == null) return null;
    var text = raw.trim();
    if (text.isEmpty) return null;
    if (text.startsWith('#')) text = text.substring(1);
    if (text.length == 3) {
      // 短格式 #rgb → #rrggbb
      text = text.split('').map((c) => '$c$c').join();
    }
    if (text.length != 6 && text.length != 8) return null;
    final value = int.tryParse(text, radix: 16);
    if (value == null) return null;
    return text.length == 6 ? Color(0xFF000000 | value) : Color(value);
  }

  /// 事件 / 分类的显示颜色：优先事件自身颜色，其次分类颜色，最后主题色。
  static Color resolve(
    BuildContext context, {
    required String eventColor,
    String categoryColor = '',
  }) {
    return parseHex(eventColor) ??
        parseHex(categoryColor) ??
        context.colors.primary;
  }
}
