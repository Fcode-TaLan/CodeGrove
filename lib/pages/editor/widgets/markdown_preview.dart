/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/widgets/cached_network_image.dart';

/// 编辑器用的轻量 Markdown 预览。
///
/// 只覆盖论坛编辑器工具栏能插入的语法：标题、粗体、斜体、删除线、
/// 行内代码、代码块、引用、无序 / 有序列表、链接、图片、分割线。
/// 它是「所见即所得」的近似预览，服务端最终渲染由 s9e/TextFormatter
/// 完成（方言略有差异，例如 @提及、表情、B 站嵌入等扩展语法不在此处处理）。
///
/// 解析是纯 Dart、同步完成的，配合外层防抖即可做到边写边看。
class MarkdownPreview extends StatelessWidget {
  const MarkdownPreview({
    super.key,
    required this.source,
    this.padding = const EdgeInsets.all(FUITokens.gap14),
  });

  final String source;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;
    final text = source.trimRight();
    if (text.trim().isEmpty) {
      return Padding(
        padding: padding,
        child: Text(
          l10n.editorPreviewEmpty,
          style: TextStyle(color: colors.textTertiary, fontSize: 14),
        ),
      );
    }

    final blocks = _MarkdownParser(text).parse();
    return SelectionArea(
      child: SingleChildScrollView(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < blocks.length; i++) ...[
              if (i > 0) SizedBox(height: _gapAfter(blocks[i - 1], blocks[i])),
              _BlockView(block: blocks[i]),
            ],
          ],
        ),
      ),
    );
  }

  static double _gapAfter(_Block a, _Block b) {
    // 列表项之间、段落与紧随的列表之间收紧一点，其余用标准段距。
    if (a is _ListBlock && b is _ListBlock) return FUITokens.gap6;
    return FUITokens.gap12;
  }
}

// ---------------------------------------------------------------------------
// 数据模型
// ---------------------------------------------------------------------------

sealed class _Block {
  const _Block();
}

class _HeadingBlock extends _Block {
  const _HeadingBlock(this.level, this.text);
  final int level;
  final String text;
}

class _ParagraphBlock extends _Block {
  const _ParagraphBlock(this.text);
  final String text;
}

class _QuoteBlock extends _Block {
  const _QuoteBlock(this.text);
  final String text;
}

class _CodeBlock extends _Block {
  const _CodeBlock(this.code, this.language);
  final String code;
  final String? language;
}

class _ListBlock extends _Block {
  const _ListBlock(this.ordered, this.items);
  final bool ordered;
  final List<String> items;
}

class _RuleBlock extends _Block {
  const _RuleBlock();
}

class _ImageBlock extends _Block {
  const _ImageBlock(this.url, this.alt);
  final String url;
  final String alt;
}

// ---------------------------------------------------------------------------
// 块级解析
// ---------------------------------------------------------------------------

class _MarkdownParser {
  _MarkdownParser(this.source);

  final String source;

  static final RegExp _heading = RegExp(r'^(#{1,6})\s+(.*)$');
  static final RegExp _rule = RegExp(r'^\s{0,3}([-*_])(\s*\1){2,}\s*$');
  static final RegExp _bullet = RegExp(r'^(\s*)[-*+]\s+(.*)$');
  static final RegExp _numbered = RegExp(r'^(\s*)\d+[.)]\s+(.*)$');
  static final RegExp _fence = RegExp(r'^\s*```\s*([\w+-]*)\s*$');
  static final RegExp _imageOnly = RegExp(
    r'^!\[([^\]]*)\]\((\S+?)(?:\s+"[^"]*")?\)\s*$',
  );

  List<_Block> parse() {
    final lines = source.replaceAll('\r\n', '\n').split('\n');
    final blocks = <_Block>[];
    var i = 0;

    while (i < lines.length) {
      final line = lines[i];

      if (line.trim().isEmpty) {
        i++;
        continue;
      }

      // 围栏代码块
      final fence = _fence.firstMatch(line);
      if (fence != null) {
        final lang = fence.group(1);
        final buf = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
          buf.add(lines[i]);
          i++;
        }
        i++; // 跳过结束围栏
        blocks.add(_CodeBlock(buf.join('\n'), lang?.isEmpty == true ? null : lang));
        continue;
      }

      // 标题
      final heading = _heading.firstMatch(line);
      if (heading != null) {
        blocks.add(_HeadingBlock(heading.group(1)!.length, heading.group(2)!));
        i++;
        continue;
      }

      // 分割线
      if (_rule.hasMatch(line)) {
        blocks.add(const _RuleBlock());
        i++;
        continue;
      }

      // 引用（连续 > 行合并）
      if (line.trimLeft().startsWith('>')) {
        final buf = <String>[];
        while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
          buf.add(lines[i].trimLeft().replaceFirst(RegExp(r'^>\s?'), ''));
          i++;
        }
        blocks.add(_QuoteBlock(buf.join('\n')));
        continue;
      }

      // 列表（连续同类项合并）
      final bullet = _bullet.firstMatch(line);
      final numbered = _numbered.firstMatch(line);
      if (bullet != null || numbered != null) {
        final ordered = numbered != null;
        final items = <String>[];
        while (i < lines.length) {
          final m = ordered
              ? _numbered.firstMatch(lines[i])
              : _bullet.firstMatch(lines[i]);
          if (m == null) break;
          items.add(m.group(2)!);
          i++;
        }
        blocks.add(_ListBlock(ordered, items));
        continue;
      }

      // 独占一行的图片
      final image = _imageOnly.firstMatch(line.trim());
      if (image != null) {
        blocks.add(_ImageBlock(image.group(2)!, image.group(1)!));
        i++;
        continue;
      }

      // 段落：连续非空、非特殊行合并
      final buf = <String>[line];
      i++;
      while (i < lines.length) {
        final next = lines[i];
        if (next.trim().isEmpty ||
            _heading.hasMatch(next) ||
            _rule.hasMatch(next) ||
            _fence.hasMatch(next) ||
            next.trimLeft().startsWith('>') ||
            _bullet.hasMatch(next) ||
            _numbered.hasMatch(next) ||
            _imageOnly.hasMatch(next.trim())) {
          break;
        }
        buf.add(next);
        i++;
      }
      blocks.add(_ParagraphBlock(buf.join('\n')));
    }

    return blocks;
  }
}

// ---------------------------------------------------------------------------
// 渲染
// ---------------------------------------------------------------------------

class _BlockView extends StatelessWidget {
  const _BlockView({required this.block});

  final _Block block;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const baseSize = 14.0;
    final baseStyle = TextStyle(
      color: colors.textPrimary,
      fontSize: baseSize,
      height: 1.6,
    );

    switch (block) {
      case _HeadingBlock(:final level, :final text):
        final size = switch (level) {
          1 => 22.0,
          2 => 19.0,
          3 => 17.0,
          _ => 15.0,
        };
        return Padding(
          padding: const EdgeInsets.only(top: FUITokens.gap4),
          child: _InlineText(
            text,
            baseStyle: baseStyle.copyWith(
              fontSize: size,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
        );
      case _ParagraphBlock(:final text):
        return _InlineText(text, baseStyle: baseStyle);
      case _QuoteBlock(:final text):
        return Container(
          padding: const EdgeInsets.fromLTRB(
            FUITokens.gap12,
            FUITokens.gap8,
            FUITokens.gap12,
            FUITokens.gap8,
          ),
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            borderRadius: BorderRadius.circular(FUITokens.radiusSm),
            border: Border(
              left: BorderSide(color: colors.primary, width: 3),
            ),
          ),
          child: _InlineText(
            text,
            baseStyle: baseStyle.copyWith(color: colors.textSecondary),
          ),
        );
      case _CodeBlock(:final code, :final language):
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(FUITokens.gap12),
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            borderRadius: BorderRadius.circular(FUITokens.radiusSm),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (language != null) ...[
                Text(
                  language,
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: FUITokens.gap6),
              ],
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(
                  code,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 12.5,
                    height: 1.5,
                    fontFamily: 'monospace',
                    fontFamilyFallback: const ['Consolas', 'Menlo', 'Courier'],
                  ),
                ),
              ),
            ],
          ),
        );
      case _ListBlock(:final ordered, :final items):
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: FUITokens.gap4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text(
                        ordered ? '${i + 1}.' : '•',
                        style: baseStyle.copyWith(color: colors.textSecondary),
                      ),
                    ),
                    Expanded(
                      child: _InlineText(items[i], baseStyle: baseStyle),
                    ),
                  ],
                ),
              ),
          ],
        );
      case _RuleBlock():
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: FUITokens.gap4),
          child: Divider(height: 1, thickness: 1, color: colors.border),
        );
      case _ImageBlock(:final url, :final alt):
        return _PreviewImage(url: url, alt: alt);
    }
  }
}

class _PreviewImage extends StatelessWidget {
  const _PreviewImage({required this.url, required this.alt});

  final String url;
  final String alt;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final resolved = _resolveUrl(url);
    return ClipRRect(
      borderRadius: BorderRadius.circular(FUITokens.radiusSm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: CachedNetworkImage(
          imageUrl: resolved,
          fit: BoxFit.contain,
          placeholder: () => Container(
            height: 120,
            color: colors.surfaceAlt,
            alignment: Alignment.center,
            child: const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          errorWidget: () => Container(
            height: 72,
            color: colors.surfaceAlt,
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.broken_image_outlined,
                  size: 18,
                  color: colors.textTertiary,
                ),
                const SizedBox(width: FUITokens.gap6),
                Flexible(
                  child: Text(
                    alt.isEmpty ? url : alt,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.textTertiary, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 协议相对地址（`//player.bilibili.com/...`）补上 https，
  /// 站内相对地址（`/assets/...`）保持原样交给图片加载器处理。
  static String _resolveUrl(String url) {
    if (url.startsWith('//')) return 'https:$url';
    return url;
  }
}

// ---------------------------------------------------------------------------
// 行内解析：**粗体** _斜体_ ~~删除线~~ `代码` [链接](url) ![](img)
// ---------------------------------------------------------------------------

class _InlineText extends StatelessWidget {
  const _InlineText(this.text, {required this.baseStyle});

  final String text;
  final TextStyle baseStyle;

  static final RegExp _inline = RegExp(
    r'(\*\*(?=\S)(.+?)(?<=\S)\*\*)' // **粗体**
    r'|(__(?=\S)(.+?)(?<=\S)__)' // __粗体__
    r'|(~~(?=\S)(.+?)(?<=\S)~~)' // ~~删除线~~
    r'|(`([^`]+)`)' // `代码`
    r'|(!\[([^\]]*)\]\((\S+?)(?:\s+"[^"]*")?\))' // ![alt](url)
    r'|(\[([^\]]+)\]\((\S+?)(?:\s+"[^"]*")?\))' // [text](url)
    r'|((?<![\w*])\*(?=\S)([^*\n]+?)(?<=\S)\*(?![\w*]))' // *斜体*
    r'|((?<!\w)_(?=\S)([^_\n]+?)(?<=\S)_(?!\w))', // _斜体_
    multiLine: true,
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: _spans(context, text, baseStyle, colors),
      ),
      softWrap: true,
    );
  }

  static List<InlineSpan> _spans(
    BuildContext context,
    String text,
    TextStyle base,
    FUIPalette colors,
  ) {
    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final m in _inline.allMatches(text)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start)));
      }

      if (m.group(2) != null || m.group(4) != null) {
        final inner = m.group(2) ?? m.group(4)!;
        spans.add(
          TextSpan(
            children: _spans(
              context,
              inner,
              base.copyWith(fontWeight: FontWeight.w700),
              colors,
            ),
          ),
        );
      } else if (m.group(6) != null) {
        spans.add(
          TextSpan(
            text: m.group(6),
            style: base.copyWith(decoration: TextDecoration.lineThrough),
          ),
        );
      } else if (m.group(8) != null) {
        spans.add(
          TextSpan(
            text: m.group(8),
            style: base.copyWith(
              fontFamily: 'monospace',
              fontFamilyFallback: const ['Consolas', 'Menlo', 'Courier'],
              fontSize: (base.fontSize ?? 14) - 1,
              backgroundColor: colors.surfaceAlt,
              color: colors.primary,
            ),
          ),
        );
      } else if (m.group(10) != null) {
        // 行内图片：预览里退化为可点击样式的 alt 文本，
        // 独占一行的图片由块级解析器渲染。
        final alt = m.group(10)!;
        spans.add(
          TextSpan(
            text: alt.isEmpty ? '[img]' : '[img: $alt]',
            style: base.copyWith(color: colors.primary),
          ),
        );
      } else if (m.group(13) != null) {
        final label = m.group(13)!;
        final url = m.group(14)!;
        spans.add(
          TextSpan(
            text: label,
            style: base.copyWith(
              color: colors.primary,
              decoration: TextDecoration.underline,
              decorationColor: colors.primary.withValues(alpha: 0.5),
            ),
          ),
        );
        // 链接地址与文字不同且不是纯 URL 时，用小字标出域名，便于核对。
        if (label != url && !_looksLikeUrl(label)) {
          final host = Uri.tryParse(url)?.host ?? '';
          if (host.isNotEmpty) {
            spans.add(
              TextSpan(
                text: ' ($host)',
                style: base.copyWith(
                  color: colors.textTertiary,
                  fontSize: (base.fontSize ?? 14) - 2,
                ),
              ),
            );
          }
        }
      } else if (m.group(17) != null || m.group(20) != null) {
        final inner = m.group(17) ?? m.group(20)!;
        spans.add(
          TextSpan(
            children: _spans(
              context,
              inner,
              base.copyWith(fontStyle: FontStyle.italic),
              colors,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: m.group(0)));
      }

      cursor = m.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }

  static bool _looksLikeUrl(String s) =>
      s.startsWith('http://') || s.startsWith('https://') || s.startsWith('//');
}
