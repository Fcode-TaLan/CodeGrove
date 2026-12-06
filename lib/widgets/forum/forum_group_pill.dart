import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:codegrove/data/model/group_info.dart';
import 'package:codegrove/utils/fa_icon_mapper.dart';

/// 用户组 pill：管理员配置的 FontAwesome 图标 + 组名，颜色取组色。
///
/// 用户资料页、用户目录卡片等处共用；组没有图标时只显示组名，
/// 组色无法解析时回退到次级文字色。
class ForumGroupPill extends StatelessWidget {
  const ForumGroupPill({super.key, required this.group, this.dense = false});

  final GroupInfo group;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = parseGroupColor(group.color) ?? colors.textSecondary;
    final icon = FaIconMapper.resolve(group.icon);
    final name = group.name.trim();

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 6 : 8,
        vertical: dense ? 1 : 3,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(FUITokens.radiusFull),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 11 : 13, color: accent),
            SizedBox(width: dense ? 3 : 4),
          ],
          Text(
            name,
            style: TextStyle(
              color: accent,
              fontSize: dense ? 10 : 12,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  /// 解析 Flarum 组色（`#rgb` / `#rrggbb` / `#aarrggbb`），失败返回 `null`。
  static Color? parseGroupColor(String raw) {
    var hex = raw.trim().replaceFirst('#', '');
    if (hex.length == 3) {
      hex = hex.split('').map((c) => '$c$c').join();
    }
    if (hex.length != 6 && hex.length != 8) return null;
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return null;
    return Color(hex.length == 6 ? 0xFF000000 | value : value);
  }
}
