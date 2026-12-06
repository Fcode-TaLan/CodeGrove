/*
 * @Author: cubevlmu khfahqp@gmail.com
 * @LastEditors: cubevlmu khfahqp@gmail.com
 * Copyright (c) 2026 by FlybirdGames, All Rights Reserved.
 */

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:codegrove/data/model/point_system.dart';
import 'package:codegrove/widgets/avatar.dart';
import 'package:codegrove/widgets/cached_network_image.dart';
import 'package:fin_ui/fin_ui.dart';

/// ramon-point-system 装饰效果的 Flutter 渲染器。
///
/// 扩展在前端用 CSS 预设（`less/common/decorations.less`）渲染装饰，这里把
/// 内置预设逐一翻译为 Flutter 等价效果：
/// - 名称样式：渐变类用 [ShaderMask]，纯色 + 发光用 [TextStyle.shadows]，
///   动画类用 [AnimationController] 近似（脉冲 / 位移 / 闪烁）。
/// - 帖子高亮：边框色 / 虚线 / 阴影 / 渐变边框转为 [BoxDecoration] / [Border]。
/// - 头像框 / 封面：真实图片叠加在用户头像上。
/// - 头衔：彩色胶囊 chip。
///
/// 自定义 CSS（`customCss`）无法可靠解析，统一回退到预设或默认样式。
class DecorationPreview extends StatelessWidget {
  const DecorationPreview._({
    super.key,
    required this.item,
    required this.avatarUrl,
    required this.username,
    required this.compact,
  });

  /// 根据物品类型分派到对应的预览组件。
  factory DecorationPreview({
    Key? key,
    required PointShopItem item,
    String avatarUrl = '',
    String username = '',
    bool compact = false,
  }) {
    return DecorationPreview._(
      key: key,
      item: item,
      avatarUrl: avatarUrl,
      username: username,
      compact: compact,
    );
  }

  final PointShopItem item;
  final String avatarUrl;
  final String username;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return switch (item.type) {
      PointItemType.avatar => AvatarDecorationPreview(
        item: item,
        avatarUrl: avatarUrl,
        size: compact ? 56 : 72,
      ),
      PointItemType.cover => CoverDecorationPreview(
        item: item,
        height: compact ? 56 : 80,
      ),
      PointItemType.name => NameDecorationPreview(
        item: item,
        text: username.isEmpty ? 'Username' : username,
        fontSize: compact ? 14 : 16,
      ),
      PointItemType.title => TitleDecorationPreview(
        item: item,
        compact: compact,
      ),
      PointItemType.postHighlight => PostHighlightPreview(
        item: item,
        compact: compact,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 头像框
// ═══════════════════════════════════════════════════════════════════════════

/// 头像框预览：用户头像 + 叠加的装饰框图片。
///
/// 与扩展 `ShopPage.previewAvatar` 一致：框图覆盖整个头像区域（含外圈），
/// 所以容器比头像本身大出约 15%。
class AvatarDecorationPreview extends StatelessWidget {
  const AvatarDecorationPreview({
    super.key,
    required this.item,
    this.avatarUrl = '',
    this.size = 72,
    this.showPlaceholder = true,
  });

  final PointShopItem item;
  final String avatarUrl;
  final double size;
  final bool showPlaceholder;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final frameUrl = item.resolvedImageUrl;
    final frameSize = size * 1.15;

    return SizedBox(
      width: frameSize,
      height: frameSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AvatarWidget(
            avatarUrl: avatarUrl,
            radius: size / 2,
            placeholder: showPlaceholder ? 'U' : '',
          ),
          if (frameUrl != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CachedNetworkImage(
                  imageUrl: frameUrl,
                  fit: BoxFit.contain,
                  cacheWidth: (frameSize * 2).toInt(),
                  cacheHeight: (frameSize * 2).toInt(),
                  placeholder: () => const SizedBox.shrink(),
                ),
              ),
            )
          else
            // 无图时用虚线圆环提示位置
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _DashedCirclePainter(
                    color: colors.borderStrong,
                    strokeWidth: 1.5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 在头像外叠加已装备的头像框（用于帖子列表 / 用户卡片等处）。
///
/// [child] 通常是 [AvatarWidget]；[frameUrl] 为空时原样返回 [child]。
/// 框图比头像大出 [overflow] 像素，向外溢出而不改变布局尺寸。
class AvatarFrameOverlay extends StatelessWidget {
  const AvatarFrameOverlay({
    super.key,
    required this.child,
    this.frameUrl,
    this.overflow = 4,
  });

  final Widget child;
  final String? frameUrl;
  final double overflow;

  @override
  Widget build(BuildContext context) {
    final url = frameUrl?.trim() ?? '';
    if (url.isEmpty) return child;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          left: -overflow,
          top: -overflow,
          right: -overflow,
          bottom: -overflow,
          child: IgnorePointer(
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.contain,
              placeholder: () => const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 封面
// ═══════════════════════════════════════════════════════════════════════════

/// 封面预览：按比例裁剪填充的图片。
class CoverDecorationPreview extends StatelessWidget {
  const CoverDecorationPreview({
    super.key,
    required this.item,
    this.height = 80,
    this.width,
    this.borderRadius = FUITokens.radiusMd,
  });

  final PointShopItem item;
  final double height;
  final double? width;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final url = item.resolvedImageUrl;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width ?? double.infinity,
        height: height,
        child: url == null
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceAlt,
                  border: Border.all(color: colors.border),
                ),
                child: Icon(
                  Icons.image_outlined,
                  color: colors.textTertiary,
                  size: height * 0.35,
                ),
              )
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                cacheWidth: (height * 4).toInt(),
                placeholder: () => DecoratedBox(
                  decoration: BoxDecoration(color: colors.surfaceAlt),
                ),
              ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 名称样式
// ═══════════════════════════════════════════════════════════════════════════

/// 名称样式预览：把 24 种内置预设翻译为 Flutter 文本效果。
class NameDecorationPreview extends StatefulWidget {
  const NameDecorationPreview({
    super.key,
    required this.item,
    required this.text,
    this.fontSize = 16,
    this.fontWeight = FontWeight.w700,
    this.animate = true,
  });

  final PointShopItem item;
  final String text;
  final double fontSize;
  final FontWeight fontWeight;

  /// 是否播放动画（列表中大量预览时可关闭以省电）。
  final bool animate;

  @override
  State<NameDecorationPreview> createState() => _NameDecorationPreviewState();
}

class _NameDecorationPreviewState extends State<NameDecorationPreview>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  NameStyleSpec get _spec => NameStyleSpec.resolve(widget.item.styleKey);

  bool get _shouldAnimate =>
      widget.animate && _spec.animated && !_spec.isStaticFallback;

  @override
  void initState() {
    super.initState();
    _ensureController();
  }

  @override
  void didUpdateWidget(covariant NameDecorationPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.styleKey != widget.item.styleKey ||
        oldWidget.animate != widget.animate) {
      _ensureController();
    }
  }

  void _ensureController() {
    final spec = _spec;
    if (_shouldAnimate) {
      _controller?.dispose();
      _controller = AnimationController(
        vsync: this,
        duration: spec.duration,
      )..repeat();
    } else {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return _buildStatic(context, 0);
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => _buildStatic(context, controller.value),
    );
  }

  Widget _buildStatic(BuildContext context, double t) {
    final spec = _spec;
    final base = TextStyle(
      fontSize: widget.fontSize,
      fontWeight: widget.fontWeight,
      fontStyle: spec.italic ? FontStyle.italic : FontStyle.normal,
      letterSpacing: spec.letterSpacing,
      fontFamily: spec.monospace ? 'monospace' : null,
      height: 1.2,
    );

    Widget text = Text(
      widget.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: base.copyWith(
        color: spec.colorAt(t),
        shadows: spec.shadowsAt(t),
      ),
    );

    if (spec.gradient != null) {
      text = ShaderMask(
        shaderCallback: (bounds) => spec.gradientAt(t).createShader(bounds),
        blendMode: BlendMode.srcIn,
        child: Text(
          widget.text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: base.copyWith(color: Colors.white, shadows: spec.shadowsAt(t)),
        ),
      );
    }

    if (spec.opacityAt(t) < 1) {
      text = Opacity(opacity: spec.opacityAt(t).clamp(0.0, 1.0), child: text);
    }

    if (spec.scaleAt(t) != 1) {
      text = Transform.scale(scale: spec.scaleAt(t), child: text);
    }

    if (spec.translateAt(t) != Offset.zero) {
      text = Transform.translate(offset: spec.translateAt(t), child: text);
    }

    if (spec.rotate != 0) {
      text = Transform.rotate(angle: spec.rotate, child: text);
    }

    if (spec.blurSigma > 0) {
      final sigma = spec.blurSigma * spec.blurFactorAt(t);
      text = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: text,
      );
    }

    if (spec.underlineColor != null) {
      text = DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: spec.underlineColor!, width: 2),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: text,
        ),
      );
    }

    if (spec.caretColor != null) {
      final visible = spec.caretVisibleAt(t);
      text = DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(
              color: visible ? spec.caretColor! : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: text,
        ),
      );
    }

    if (spec.borderColor != null) {
      text = DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: spec.borderColor!, width: 3),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: text,
        ),
      );
    }

    if (spec.prefixGlyph != null) {
      text = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            spec.prefixGlyph!,
            style: TextStyle(
              fontSize: widget.fontSize * 0.75,
              color: spec.prefixColor ?? spec.colorAt(t),
            ),
          ),
          const SizedBox(width: 2),
          Flexible(child: text),
        ],
      );
    }

    return text;
  }
}

/// 名称样式预设的渲染规格。
///
/// 每个预设对应扩展 `decorations.less` 中的一条 `.ps-deco(ps-name-xxx)`。
/// [t] 为 0~1 的动画进度，静态预设忽略该参数。
class NameStyleSpec {
  const NameStyleSpec._({
    required this.key,
    this.gradient,
    this.gradientStops,
    this.gradientAngle = 0,
    this.color,
    this.shadows = const [],
    this.animated = false,
    this.duration = const Duration(seconds: 2),
    this.italic = false,
    this.monospace = false,
    this.letterSpacing = 0,
    this.rotate = 0,
    this.blurSigma = 0,
    this.underlineColor,
    this.caretColor,
    this.borderColor,
    this.prefixGlyph,
    this.prefixColor,
    this.isStaticFallback = false,
    this.pulseShadows,
    this.pulseOpacity,
    this.pulseScale,
    this.pulseBlur,
    this.slideGradient = false,
    this.slideShadows,
    this.flicker = false,
    this.caretBlink = false,
    this.hueShift = false,
  });

  final String key;

  /// 渐变色标（为 null 时使用纯色 [color]）。
  final List<Color>? gradient;

  /// 渐变 stops（与 [gradient] 等长；为 null 时均匀分布）。
  final List<double>? gradientStops;

  /// 渐变角度（度，0 = 从左到右，90 = 从上到下）。
  final double gradientAngle;

  /// 纯色。
  final Color? color;

  /// 静态阴影。
  final List<Shadow> shadows;

  final bool animated;
  final Duration duration;
  final bool italic;
  final bool monospace;
  final double letterSpacing;
  final double rotate;
  final double blurSigma;
  final Color? underlineColor;
  final Color? caretColor;
  final Color? borderColor;
  final String? prefixGlyph;
  final Color? prefixColor;

  /// 自定义 CSS 无法解析时的回退标记。
  final bool isStaticFallback;

  // 动画描述
  final List<List<Shadow>>? pulseShadows;
  final List<double>? pulseOpacity;
  final List<double>? pulseScale;
  final List<double>? pulseBlur;
  final bool slideGradient;
  final List<Offset>? slideShadows;
  final bool flicker;
  final bool caretBlink;
  final bool hueShift;

  static const Color _gold = Color(0xFFFFD700);
  static const Color _pink = Color(0xFFFF4DD2);
  static const Color _cyan = Color(0xFF00F6FF);
  static const Color _magenta = Color(0xFFFF00EA);

  /// 根据 [styleKey] 解析预设；未知键回退到默认主题色。
  static NameStyleSpec resolve(String styleKey) {
    final key = styleKey.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9_-]'),
      '',
    );
    return _presets[key] ?? _fallback(key);
  }

  static NameStyleSpec _fallback(String key) {
    return NameStyleSpec._(
      key: key.isEmpty ? 'default' : key,
      color: null,
      isStaticFallback: true,
    );
  }

  static const Map<String, NameStyleSpec> _presets = {
    'gold': NameStyleSpec._(
      key: 'gold',
      color: _gold,
      shadows: [
        Shadow(color: _gold, blurRadius: 6),
        Shadow(color: Color(0x80FFD700), blurRadius: 12),
      ],
    ),
    'gold-pulse': NameStyleSpec._(
      key: 'gold-pulse',
      color: _gold,
      animated: true,
      duration: Duration(seconds: 2),
      pulseShadows: [
        [
          Shadow(color: _gold, blurRadius: 4),
          Shadow(color: Color(0x4DFFD700), blurRadius: 8),
        ],
        [
          Shadow(color: _gold, blurRadius: 12),
          Shadow(color: Color(0xCCFFD700), blurRadius: 24),
        ],
      ],
    ),
    'rainbow': NameStyleSpec._(
      key: 'rainbow',
      gradient: [
        Color(0xFFFF0000),
        Color(0xFFFF8800),
        Color(0xFFFFEE00),
        Color(0xFF00FF00),
        Color(0xFF00DDFF),
        Color(0xFF0088FF),
        Color(0xFFAA00FF),
        Color(0xFFFF0088),
        Color(0xFFFF0000),
      ],
      animated: true,
      duration: Duration(seconds: 3),
      slideGradient: true,
    ),
    'neon': NameStyleSpec._(
      key: 'neon',
      color: Color(0xFFFFFFFF),
      animated: true,
      duration: Duration(milliseconds: 2500),
      pulseShadows: [
        [
          Shadow(color: Color(0xFFFFFFFF), blurRadius: 4),
          Shadow(color: _cyan, blurRadius: 8),
          Shadow(color: _cyan, blurRadius: 16),
          Shadow(color: Color(0xFF0066FF), blurRadius: 24),
        ],
        [
          Shadow(color: Color(0xFFFFFFFF), blurRadius: 2),
          Shadow(color: _cyan, blurRadius: 4),
          Shadow(color: _cyan, blurRadius: 8),
          Shadow(color: Color(0xFF0066FF), blurRadius: 12),
        ],
      ],
    ),
    'fire': NameStyleSpec._(
      key: 'fire',
      gradient: [Color(0xFFFFF200), Color(0xFFFF8800), Color(0xFFFF0000)],
      gradientAngle: 90,
      animated: true,
      duration: Duration(milliseconds: 1500),
      pulseShadows: [
        [
          Shadow(color: Color(0xFFFF6600), blurRadius: 4),
          Shadow(color: Color(0x99FF5000), blurRadius: 8),
        ],
        [
          Shadow(color: Color(0xFFFF8800), blurRadius: 8),
          Shadow(color: Color(0xE6FF5000), blurRadius: 16),
        ],
      ],
    ),
    'ice': NameStyleSpec._(
      key: 'ice',
      color: Color(0xFFE0F7FF),
      animated: true,
      duration: Duration(seconds: 3),
      pulseShadows: [
        [
          Shadow(color: Color(0xFF80DFFF), blurRadius: 4),
          Shadow(color: Color(0xFF4DC4FF), blurRadius: 8),
          Shadow(color: Color(0xFF0099FF), blurRadius: 16),
        ],
        [
          Shadow(color: Color(0xFFB3ECFF), blurRadius: 6),
          Shadow(color: Color(0xFF4DC4FF), blurRadius: 14),
          Shadow(color: Color(0xFF0099FF), blurRadius: 28),
        ],
      ],
    ),
    'glitch': NameStyleSpec._(
      key: 'glitch',
      color: Color(0xFFFFFFFF),
      animated: true,
      duration: Duration(milliseconds: 300),
      slideShadows: [
        Offset(2, 0),
        Offset(-2, 0),
        Offset(2, 2),
        Offset(-2, 2),
      ],
    ),
    'shine': NameStyleSpec._(
      key: 'shine',
      gradient: [
        Color(0xFF888888),
        Color(0xFF888888),
        Color(0xFFFFFFFF),
        Color(0xFF888888),
        Color(0xFF888888),
      ],
      gradientStops: [0, 0.4, 0.5, 0.6, 1],
      animated: true,
      duration: Duration(milliseconds: 2500),
      slideGradient: true,
    ),
    'galaxy': NameStyleSpec._(
      key: 'galaxy',
      gradient: [_magenta, _cyan, Color(0xFFAA00FF), _magenta],
      animated: true,
      duration: Duration(seconds: 4),
      slideGradient: true,
      shadows: [Shadow(color: Color(0x99AA00FF), blurRadius: 6)],
    ),
    'breath': NameStyleSpec._(
      key: 'breath',
      color: _pink,
      animated: true,
      duration: Duration(seconds: 2),
      pulseShadows: [
        [Shadow(color: _pink, blurRadius: 6)],
        [
          Shadow(color: _pink, blurRadius: 16),
          Shadow(color: Color(0x99FF4DD2), blurRadius: 32),
        ],
      ],
      pulseScale: [1, 1.08],
    ),
    'royal': NameStyleSpec._(
      key: 'royal',
      gradient: [
        Color(0xFFBF953F),
        Color(0xFFFCF6BA),
        Color(0xFFB38728),
        Color(0xFFFBF5B7),
        Color(0xFFAA771C),
      ],
      gradientAngle: 135,
      animated: true,
      duration: Duration(seconds: 4),
      slideGradient: true,
      shadows: [Shadow(color: Color(0x80FCF6BA), blurRadius: 4)],
    ),
    'matrix': NameStyleSpec._(
      key: 'matrix',
      color: Color(0xFF00FF41),
      monospace: true,
      animated: true,
      duration: Duration(milliseconds: 150),
      pulseShadows: [
        [
          Shadow(color: Color(0xFF00FF41), blurRadius: 5),
          Shadow(color: Color(0xFF00FF41), blurRadius: 10),
        ],
        [Shadow(color: Color(0xFF00FF41), blurRadius: 3)],
      ],
      pulseOpacity: [1, 0.85],
    ),
    'typer': NameStyleSpec._(
      key: 'typer',
      color: Color(0xFFFFFFFF),
      caretColor: Color(0xFFFF3366),
      caretBlink: true,
      animated: true,
      duration: Duration(milliseconds: 800),
    ),
    'mercury': NameStyleSpec._(
      key: 'mercury',
      gradient: [
        Color(0xFFC0C0C0),
        Color(0xFFFFFFFF),
        Color(0xFF808080),
        Color(0xFFFFFFFF),
        Color(0xFFC0C0C0),
      ],
      gradientAngle: 135,
      animated: true,
      duration: Duration(seconds: 4),
      slideGradient: true,
    ),
    'huecycle': NameStyleSpec._(
      key: 'huecycle',
      color: Color(0xFFFF0080),
      animated: true,
      duration: Duration(seconds: 3),
      hueShift: true,
      shadows: [Shadow(color: Color(0xFFFF0080), blurRadius: 8)],
    ),
    'blur': NameStyleSpec._(
      key: 'blur',
      color: _pink,
      animated: true,
      duration: Duration(milliseconds: 2500),
      blurSigma: 1.5,
      pulseBlur: [0, 1],
      pulseShadows: [
        [Shadow(color: _pink, blurRadius: 8)],
        [
          Shadow(color: _pink, blurRadius: 20),
          Shadow(color: _pink, blurRadius: 40),
        ],
      ],
    ),
    'lightning': NameStyleSpec._(
      key: 'lightning',
      color: Color(0xFFFFFACD),
      animated: true,
      duration: Duration(seconds: 4),
      flicker: true,
      shadows: [Shadow(color: Color(0xFFFFEB3B), blurRadius: 2)],
    ),
    'underline': NameStyleSpec._(
      key: 'underline',
      color: Color(0xFFFFFFFF),
      underlineColor: Color(0xFFFF3366),
    ),
    'toxic': NameStyleSpec._(
      key: 'toxic',
      color: Color(0xFFAAFF00),
      italic: true,
      animated: true,
      duration: Duration(seconds: 2),
      pulseShadows: [
        [
          Shadow(color: Color(0xFF5A8A00), blurRadius: 4, offset: Offset(0, 2)),
          Shadow(color: Color(0xFFAAFF00), blurRadius: 8),
        ],
        [
          Shadow(color: Color(0xFF5A8A00), blurRadius: 12, offset: Offset(0, 6)),
          Shadow(color: Color(0xFFAAFF00), blurRadius: 20),
          Shadow(color: Color(0x80AAFF00), blurRadius: 30),
        ],
      ],
    ),
    'vhs': NameStyleSpec._(
      key: 'vhs',
      color: Color(0xFFFFFFFF),
      animated: true,
      duration: Duration(milliseconds: 500),
      slideShadows: [
        Offset(0, 0),
        Offset(1, 0),
        Offset(-1, 1),
        Offset(0, -1),
        Offset(0, 0),
      ],
    ),
    'glass': NameStyleSpec._(
      key: 'glass',
      gradient: [Color(0x4DFFFFFF), Color(0x0DFFFFFF)],
      gradientAngle: 90,
      animated: true,
      duration: Duration(seconds: 4),
      shadows: [
        Shadow(color: Color(0x66FFFFFF), offset: Offset(0, 1)),
        Shadow(color: Color(0x4D000000), offset: Offset(0, -1)),
        Shadow(color: Color(0x80FFFFFF), blurRadius: 12),
      ],
    ),
    'stamp': NameStyleSpec._(
      key: 'stamp',
      color: Color(0xFFC0392B),
      monospace: true,
      letterSpacing: 2,
      rotate: -3 * math.pi / 180,
      borderColor: Color(0xFFC0392B),
      shadows: [Shadow(color: Color(0xFF8B0000), offset: Offset(2, 2))],
      animated: true,
      duration: Duration(milliseconds: 1800),
      pulseOpacity: [1, 0.85, 1],
    ),
    'hearts': NameStyleSpec._(
      key: 'hearts',
      color: _pink,
      shadows: [Shadow(color: _pink, blurRadius: 6)],
      prefixGlyph: '♥',
      prefixColor: _pink,
    ),
    'sparkle': NameStyleSpec._(
      key: 'sparkle',
      color: _gold,
      shadows: [Shadow(color: _gold, blurRadius: 6)],
      prefixGlyph: '✦',
      prefixColor: Color(0xFFFFFFFF),
    ),
  };

  // ─────────────────────────── 按时间采样 ───────────────────────────

  /// 当前帧的文字颜色（无渐变时使用）。
  Color colorAt(double t) {
    if (hueShift && color != null) {
      return HSVColor.fromColor(
        color!,
      ).withHue((HSVColor.fromColor(color!).hue + t * 360) % 360).toColor();
    }
    return color ?? const Color(0xFF000000);
  }

  /// 当前帧的渐变着色器。
  Gradient gradientAt(double t) {
    final colors = gradient ?? const [Color(0xFF000000), Color(0xFF000000)];
    final begin = _angleToAlignment(gradientAngle);
    final end = Alignment(-begin.x, -begin.y);
    final stops = gradientStops;
    if (slideGradient) {
      // background-position 位移：让渐变沿主轴平移一个周期
      final shift = t * 2 - 1; // -1 → 1
      return LinearGradient(
        begin: Alignment(begin.x + shift, begin.y),
        end: Alignment(end.x + shift, end.y),
        colors: colors,
        stops: stops,
        tileMode: TileMode.repeated,
      );
    }
    return LinearGradient(begin: begin, end: end, colors: colors, stops: stops);
  }

  /// 当前帧的阴影列表。
  List<Shadow> shadowsAt(double t) {
    if (slideShadows != null) {
      final offsets = slideShadows!;
      final idx = (t * offsets.length).floor().clamp(0, offsets.length - 1);
      final offset = offsets[idx];
      return [
        Shadow(color: _magenta, offset: offset),
        Shadow(color: _cyan, offset: -offset),
      ];
    }
    if (flicker) {
      // lightning: 92% 时间弱光，93%~97% 强光闪烁
      if (t >= 0.93 && t < 0.96) {
        return const [
          Shadow(color: Color(0xFFFFFFFF), blurRadius: 20),
          Shadow(color: Color(0xFFFFEB3B), blurRadius: 40),
          Shadow(color: Color(0xFFFFC107), blurRadius: 60),
        ];
      }
      if (t >= 0.96 && t < 0.97) {
        return const [
          Shadow(color: Color(0xFFFFFFFF), blurRadius: 30),
          Shadow(color: Color(0xFFFFEB3B), blurRadius: 60),
        ];
      }
      return shadows;
    }
    final pulse = pulseShadows;
    if (pulse != null && pulse.length >= 2) {
      final phase = _pingPong(t);
      return _lerpShadows(pulse.first, pulse.last, phase);
    }
    return shadows;
  }

  double opacityAt(double t) {
    if (flicker) {
      if (t >= 0.94 && t < 0.95) return 0.3;
      if (t >= 0.96 && t < 0.97) return 0.5;
      return 1;
    }
    final pulse = pulseOpacity;
    if (pulse != null && pulse.length >= 2) {
      return _lerp(pulse.first, pulse.last, _pingPong(t));
    }
    return 1;
  }

  double scaleAt(double t) {
    final pulse = pulseScale;
    if (pulse != null && pulse.length >= 2) {
      return _lerp(pulse.first, pulse.last, _pingPong(t));
    }
    return 1;
  }

  Offset translateAt(double t) {
    if (key == 'vhs') {
      final offsets = slideShadows ?? const [Offset.zero];
      final idx = (t * offsets.length).floor().clamp(0, offsets.length - 1);
      return offsets[idx] * 0.5;
    }
    return Offset.zero;
  }

  double blurFactorAt(double t) {
    final pulse = pulseBlur;
    if (pulse != null && pulse.length >= 2) {
      return _lerp(pulse.first, pulse.last, _pingPong(t));
    }
    return 1;
  }

  bool caretVisibleAt(double t) {
    if (!caretBlink) return true;
    return t < 0.5;
  }

  // ─────────────────────────── 工具 ───────────────────────────

  static double _pingPong(double t) {
    // ease-in-out 近似：0 → 1 → 0
    final tri = t < 0.5 ? t * 2 : (1 - t) * 2;
    return Curves.easeInOut.transform(tri);
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  static List<Shadow> _lerpShadows(List<Shadow> a, List<Shadow> b, double t) {
    final length = math.max(a.length, b.length);
    return [
      for (var i = 0; i < length; i++)
        Shadow.lerp(
              i < a.length ? a[i] : _zeroShadow,
              i < b.length ? b[i] : _zeroShadow,
              t,
            ) ??
            _zeroShadow,
    ];
  }

  /// `Shadow.lerp` 的零值端点：透明且无偏移，用于补齐长度不等的一侧。
  static const Shadow _zeroShadow = Shadow(color: Color(0x00000000));

  static Alignment _angleToAlignment(double degrees) {
    final rad = degrees * math.pi / 180;
    return Alignment(math.cos(rad), math.sin(rad));
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final rect = Offset.zero & size;
    const dashCount = 24;
    const sweep = 2 * math.pi / dashCount;
    for (var i = 0; i < dashCount; i += 2) {
      canvas.drawArc(
        rect.deflate(strokeWidth / 2),
        i * sweep,
        sweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// 圆角矩形虚线描边（对应 CSS `outline-style: dashed`）。
class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.strokeWidth,
    required this.radius,
  });

  final Color color;
  final double strokeWidth;
  final double radius;

  static const double _dashLength = 6;
  static const double _gapLength = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(strokeWidth / 2),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + _dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + _gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.radius != radius;
}

// ═══════════════════════════════════════════════════════════════════════════
// 头衔
// ═══════════════════════════════════════════════════════════════════════════

/// 头衔预览：彩色胶囊 chip（与扩展 `.ps-title-*` 一致）。
class TitleDecorationPreview extends StatelessWidget {
  const TitleDecorationPreview({
    super.key,
    required this.item,
    this.compact = false,
    this.fontSize,
  });

  final PointShopItem item;
  final bool compact;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = parsePointColor(item.color) ?? colors.primary;
    final text = (item.titleText?.trim().isNotEmpty == true)
        ? item.titleText!.trim()
        : item.name;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(FUITokens.radiusFull),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: accent,
          fontSize: fontSize ?? (compact ? 11 : 12),
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 帖子高亮
// ═══════════════════════════════════════════════════════════════════════════

/// 帖子高亮预览：模拟一张帖子卡片并套用高亮样式。
class PostHighlightPreview extends StatefulWidget {
  const PostHighlightPreview({
    super.key,
    required this.item,
    this.compact = false,
    this.animate = true,
  });

  final PointShopItem item;
  final bool compact;
  final bool animate;

  @override
  State<PostHighlightPreview> createState() => _PostHighlightPreviewState();
}

class _PostHighlightPreviewState extends State<PostHighlightPreview>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  PostHighlightSpec get _spec =>
      PostHighlightSpec.resolve(widget.item.styleKey);

  @override
  void initState() {
    super.initState();
    _ensureController();
  }

  @override
  void didUpdateWidget(covariant PostHighlightPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.styleKey != widget.item.styleKey ||
        oldWidget.animate != widget.animate) {
      _ensureController();
    }
  }

  void _ensureController() {
    final spec = _spec;
    _controller?.dispose();
    if (widget.animate && spec.glowAnimated) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2500),
      )..repeat(reverse: true);
    } else {
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return _build(context, 0);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => _build(context, controller.value),
    );
  }

  Widget _build(BuildContext context, double t) {
    final colors = context.colors;
    final spec = _spec;
    final compact = widget.compact;
    final width = compact ? 120.0 : 160.0;
    final height = compact ? 52.0 : 64.0;
    final radius = BorderRadius.circular(FUITokens.radiusLg);

    final Widget card;
    if (spec.gradientEdge) {
      // 双层背景：外层渐变 + 内层纯色，模拟 padding-box / border-box
      card = Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFF7E5F),
              Color(0xFFFEB47B),
              Color(0xFF6DD5ED),
              Color(0xFF2193B0),
            ],
          ),
          borderRadius: radius,
        ),
        padding: const EdgeInsets.all(2),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(FUITokens.radiusLg - 2),
          ),
          padding: EdgeInsets.all(compact ? 8 : 12),
          child: _skeletonBody(context, compact),
        ),
      );
    } else {
      card = Container(
        width: width,
        height: height,
        decoration: spec.decorationAt(t, surface: colors.surface),
        padding: EdgeInsets.all(compact ? 8 : 12),
        child: _skeletonBody(context, compact),
      );
    }

    final Widget painted = spec.needsDashedPainter
        ? CustomPaint(
            foregroundPainter: _DashedRRectPainter(
              color: spec.outlineColor!,
              strokeWidth: 2,
              radius: FUITokens.radiusLg,
            ),
            child: card,
          )
        : card;

    return Padding(padding: const EdgeInsets.all(4), child: painted);
  }

  Widget _skeletonBody(BuildContext context, bool compact) {
    final colors = context.colors;
    return Row(
      children: [
        Container(
          width: compact ? 22 : 28,
          height: compact ? 22 : 28,
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: compact ? 6 : 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: compact ? 6 : 8,
                decoration: BoxDecoration(
                  color: colors.surfaceAlt,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              SizedBox(height: compact ? 4 : 6),
              FractionallySizedBox(
                widthFactor: 0.6,
                child: Container(
                  height: compact ? 6 : 8,
                  decoration: BoxDecoration(
                    color: colors.surfaceAlt,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 帖子高亮预设的渲染规格（对应扩展 `.ps-posthl-*`）。
class PostHighlightSpec {
  const PostHighlightSpec._({
    required this.key,
    this.outlineColor,
    this.dashed = false,
    this.shadow,
    this.gradientEdge = false,
    this.glowAnimated = false,
    this.isFallback = false,
  });

  final String key;

  /// `outline: 2px solid <color>`，offset 4px。
  final Color? outlineColor;
  final bool dashed;
  final List<BoxShadow>? shadow;
  final bool gradientEdge;
  final bool glowAnimated;
  final bool isFallback;

  static const Color _accentFallback = Color(0xFF6CC04A);

  static PostHighlightSpec resolve(String styleKey) {
    final key = styleKey.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9_-]'),
      '',
    );
    return _presets[key] ??
        PostHighlightSpec._(
          key: key.isEmpty ? 'default' : key,
          outlineColor: _accentFallback.withValues(alpha: 0.5),
          isFallback: true,
        );
  }

  static const Map<String, PostHighlightSpec> _presets = {
    'gold-border': PostHighlightSpec._(
      key: 'gold-border',
      outlineColor: Color(0xFFD6A200),
    ),
    'silver-border': PostHighlightSpec._(
      key: 'silver-border',
      outlineColor: Color(0xFF9DA3AD),
    ),
    'glow-blue': PostHighlightSpec._(
      key: 'glow-blue',
      outlineColor: Color(0xFF2F81F7),
      glowAnimated: true,
    ),
    'glow-purple': PostHighlightSpec._(
      key: 'glow-purple',
      outlineColor: Color(0xFF8B5CF6),
      glowAnimated: true,
    ),
    'glow-green': PostHighlightSpec._(
      key: 'glow-green',
      outlineColor: Color(0xFF16A34A),
      glowAnimated: true,
    ),
    'ribbon-red': PostHighlightSpec._(
      key: 'ribbon-red',
      outlineColor: Color(0xFFDC2626),
      dashed: true,
    ),
    'ribbon-gold': PostHighlightSpec._(
      key: 'ribbon-gold',
      outlineColor: Color(0xFFD6A200),
      dashed: true,
    ),
    'dashed-accent': PostHighlightSpec._(
      key: 'dashed-accent',
      outlineColor: _accentFallback,
      dashed: true,
    ),
    'shadow-soft': PostHighlightSpec._(
      key: 'shadow-soft',
      shadow: [
        BoxShadow(
          color: Color(0x1A000000),
          offset: Offset(0, 8),
          blurRadius: 24,
        ),
      ],
    ),
    'gradient-edge': PostHighlightSpec._(
      key: 'gradient-edge',
      gradientEdge: true,
    ),
  };

  BoxDecoration decorationAt(double t, {required Color surface}) {
    final outline = outlineColor;
    if (outline != null) {
      final glow = glowAnimated ? _lerp(0.0, 0.35, t) : 0.0;
      return BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        border: dashed ? null : Border.all(color: outline, width: 2),
        boxShadow: [
          if (glowAnimated)
            BoxShadow(
              color: outline.withValues(alpha: glow),
              blurRadius: 0,
              spreadRadius: 8 * t,
            ),
        ],
      );
    }

    return BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(FUITokens.radiusLg),
      boxShadow: shadow,
    );
  }

  /// 虚线边框需要 CustomPaint，这里暴露给预览组件使用。
  bool get needsDashedPainter => dashed && outlineColor != null;

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
}

// ═══════════════════════════════════════════════════════════════════════════
// 工具
// ═══════════════════════════════════════════════════════════════════════════

/// 解析 `#rgb` / `#rrggbb` / `#aarrggbb` 颜色字符串。
Color? parsePointColor(String? raw) {
  var hex = raw?.trim() ?? '';
  if (hex.isEmpty) return null;
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.length == 3) {
    hex = hex.split('').map((c) => '$c$c').join();
  }
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return null;
  final value = int.tryParse(hex, radix: 16);
  return value == null ? null : Color(value);
}
