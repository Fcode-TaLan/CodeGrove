/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'dart:async';

import 'package:fin_ui/fin_ui.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/editor/controller.dart';
import 'package:codegrove/pages/editor/widgets/markdown_preview.dart';

/// 左 Markdown 编辑 / 右实时预览的可拖拽分栏。
///
/// - 中间的分割线可水平拖动，左右比例限制在 25%–75% 之间；
///   双击分割线恢复 1:1。
/// - 预览对输入做 250ms 防抖，避免每个字符都重新解析。
/// - 窄屏（< 720 逻辑像素）时预览收起，只保留编辑框，由工具栏的
///   「预览」按钮切换；宽屏默认两栏同时显示。
class EditorSplitView extends StatefulWidget {
  const EditorSplitView({
    super.key,
    required this.controller,
    required this.enabled,
  });

  final EditorController controller;
  final bool enabled;

  /// 低于此宽度时退化为单栏（编辑 / 预览二选一）。
  static const double splitBreakpoint = 720;

  @override
  State<EditorSplitView> createState() => _EditorSplitViewState();
}

class _EditorSplitViewState extends State<EditorSplitView> {
  /// 左栏占比（0.25 – 0.75）。
  double _ratio = 0.5;
  bool _dragging = false;

  /// 窄屏模式下是否显示预览。
  bool _showPreviewOnNarrow = false;

  Timer? _debounce;
  String _previewSource = '';

  @override
  void initState() {
    super.initState();
    _previewSource = widget.controller.contentController.text;
    widget.controller.contentController.addListener(_onContentChanged);
  }

  @override
  void didUpdateWidget(covariant EditorSplitView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.contentController.removeListener(_onContentChanged);
      widget.controller.contentController.addListener(_onContentChanged);
      _previewSource = widget.controller.contentController.text;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    widget.controller.contentController.removeListener(_onContentChanged);
    super.dispose();
  }

  void _onContentChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(
        () => _previewSource = widget.controller.contentController.text,
      );
    });
  }

  void _onDragStart(DragStartDetails _) => setState(() => _dragging = true);

  void _onDragUpdate(DragUpdateDetails details, double totalWidth) {
    if (totalWidth <= 0) return;
    setState(() {
      _ratio = (_ratio + details.delta.dx / totalWidth).clamp(0.25, 0.75);
    });
  }

  void _onDragEnd(DragEndDetails _) => setState(() => _dragging = false);

  void _resetRatio() => setState(() => _ratio = 0.5);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= EditorSplitView.splitBreakpoint;

        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _NarrowModeSwitch(
                showPreview: _showPreviewOnNarrow,
                onChanged: (v) => setState(() => _showPreviewOnNarrow = v),
              ),
              const SizedBox(height: FUITokens.gap8),
              Expanded(
                child: _showPreviewOnNarrow
                    ? _PreviewPane(source: _previewSource)
                    : _EditorPane(
                        controller: widget.controller,
                        enabled: widget.enabled,
                      ),
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 左：Markdown 编辑
            Expanded(
              flex: (_ratio * 1000).round(),
              child: _EditorPane(
                controller: widget.controller,
                enabled: widget.enabled,
              ),
            ),
            // 中：可拖拽分割线
            _SplitHandle(
              dragging: _dragging,
              onDragStart: _onDragStart,
              onDragUpdate: (d) => _onDragUpdate(d, constraints.maxWidth),
              onDragEnd: _onDragEnd,
              onDoubleTap: _resetRatio,
              tooltip: l10n.editorSplitHandleHint,
            ),
            // 右：实时预览
            Expanded(
              flex: ((1 - _ratio) * 1000).round(),
              child: _PreviewPane(source: _previewSource),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 左栏：编辑框
// ---------------------------------------------------------------------------

class _EditorPane extends StatelessWidget {
  const _EditorPane({required this.controller, required this.enabled});

  final EditorController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context)!;

    return FUISurface(
      padding: EdgeInsets.zero,
      borderRadius: FUITokens.radiusMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PaneHeader(
            icon: ForumIcons.edit,
            label: l10n.editorPaneMarkdown,
          ),
          Expanded(
            child: TextField(
              controller: controller.contentController,
              focusNode: controller.contentFocusNode,
              enabled: enabled,
              expands: true,
              maxLines: null,
              minLines: null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              textAlignVertical: TextAlignVertical.top,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 14,
                height: 1.6,
                fontFamily: 'monospace',
                fontFamilyFallback: const ['Consolas', 'Menlo', 'Courier'],
              ),
              decoration: InputDecoration(
                hintText: l10n.postCreateContentHint,
                hintStyle: TextStyle(
                  color: colors.textTertiary,
                  fontSize: 14,
                  fontFamily: null,
                ),
                alignLabelWithHint: true,
                contentPadding: const EdgeInsets.all(FUITokens.gap14),
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 右栏：预览
// ---------------------------------------------------------------------------

class _PreviewPane extends StatelessWidget {
  const _PreviewPane({required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return FUISurface(
      padding: EdgeInsets.zero,
      backgroundColor: context.colors.surface,
      borderRadius: FUITokens.radiusMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PaneHeader(
            icon: FluentIcons.eye_24_regular,
            label: l10n.editorPanePreview,
          ),
          Expanded(child: MarkdownPreview(source: source)),
        ],
      ),
    );
  }
}

class _PaneHeader extends StatelessWidget {
  const _PaneHeader({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: FUITokens.gap12),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Icon(icon, size: FUITokens.iconSm, color: colors.textTertiary),
          const SizedBox(width: FUITokens.gap6),
          Text(
            label,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 分割线
// ---------------------------------------------------------------------------

class _SplitHandle extends StatelessWidget {
  const _SplitHandle({
    required this.dragging,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDoubleTap,
    required this.tooltip,
  });

  final bool dragging;
  final GestureDragStartCallback onDragStart;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;
  final VoidCallback onDoubleTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: onDragStart,
          onHorizontalDragUpdate: onDragUpdate,
          onHorizontalDragEnd: onDragEnd,
          onDoubleTap: onDoubleTap,
          child: SizedBox(
            width: 14,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: dragging ? 3 : 1,
                decoration: BoxDecoration(
                  color: dragging ? colors.primary : colors.border,
                  borderRadius: BorderRadius.circular(FUITokens.radiusFull),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 窄屏：编辑 / 预览切换
// ---------------------------------------------------------------------------

class _NarrowModeSwitch extends StatelessWidget {
  const _NarrowModeSwitch({required this.showPreview, required this.onChanged});

  final bool showPreview;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(
          child: FUIButton(
            label: l10n.editorPaneMarkdown,
            icon: ForumIcons.edit,
            small: true,
            fullWidth: true,
            variant: showPreview
                ? FUIButtonVariant.secondary
                : FUIButtonVariant.primary,
            onPressed: () => onChanged(false),
          ),
        ),
        const SizedBox(width: FUITokens.gap8),
        Expanded(
          child: FUIButton(
            label: l10n.editorPanePreview,
            icon: FluentIcons.eye_24_regular,
            small: true,
            fullWidth: true,
            variant: showPreview
                ? FUIButtonVariant.primary
                : FUIButtonVariant.secondary,
            onPressed: () => onChanged(true),
          ),
        ),
      ],
    );
  }
}
