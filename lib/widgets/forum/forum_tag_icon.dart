import 'package:flutter/widgets.dart';
import 'package:codegrove/data/model/tags.dart';
import 'package:codegrove/utils/fa_icon_mapper.dart';

/// 标签图标：优先显示管理员在 Flarum 后台为标签配置的 FontAwesome 图标
/// （映射到 Fluent），未配置或无法识别时回退到 [fallback]。
///
/// [fallback] 为 `null` 且标签没有可用图标时，整个组件不占位（返回
/// `SizedBox.shrink()`），适合放在文字前做可选前缀。
///
/// 非标签场景（用户组、徽章、fof-links）可直接用 [ForumTagIcon.raw] 传
/// FontAwesome 类名，或调用静态方法 [iconOf] / [iconOfClass] 只取 `IconData`。
class ForumTagIcon extends StatelessWidget {
  const ForumTagIcon({
    super.key,
    required TagInfo this.tag,
    this.size = 16,
    this.color,
    this.fallback,
  }) : iconClass = null;

  /// 直接用 FontAwesome 类名构造（用户组、徽章等非标签场景复用）。
  const ForumTagIcon.raw({
    super.key,
    required String this.iconClass,
    this.size = 16,
    this.color,
    this.fallback,
  }) : tag = null;

  final TagInfo? tag;
  final String? iconClass;
  final double size;
  final Color? color;
  final IconData? fallback;

  /// 解析标签图标；标签未配置或无法识别时返回 [fallback]（默认 `null`）。
  static IconData? iconOf(TagInfo tag, {IconData? fallback}) =>
      FaIconMapper.resolve(tag.icon) ?? fallback;

  /// 直接解析 FontAwesome 类名。
  static IconData? iconOfClass(String? iconClass, {IconData? fallback}) =>
      FaIconMapper.resolve(iconClass) ?? fallback;

  @override
  Widget build(BuildContext context) {
    final icon = FaIconMapper.resolve(iconClass ?? tag?.icon) ?? fallback;
    if (icon == null) return const SizedBox.shrink();
    return Icon(icon, size: size, color: color);
  }
}
