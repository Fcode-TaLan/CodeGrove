import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:fin_ui/fin_ui.dart';
import 'package:get/get.dart';
import 'package:codegrove/app/forum_back_button.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/data/model/uploads.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/assets/controller.dart';
import 'package:codegrove/utils/cache_utils.dart';
import 'package:codegrove/utils/shared_dialog.dart' as shared;
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:codegrove/widgets/cached_network_image.dart';
import 'package:codegrove/widgets/shared_notice.dart';

class AssetsPage extends StatefulWidget {
  const AssetsPage({
    super.key,
    this.embedded = false,
    this.selectionEnabled = false,
    this.onSelected,
  });

  final bool embedded;
  final bool selectionEnabled;
  final ValueChanged<UploadFileInfo>? onSelected;

  @override
  State<AssetsPage> createState() => _AssetsPageState();
}

class _AssetsPageState extends State<AssetsPage> {
  late final String _tag;
  late final AssetsController controller;

  @override
  void initState() {
    super.initState();
    _tag = 'AssetsPage:${identityHashCode(this)}';
    controller = Get.put(AssetsController(), tag: _tag);
  }

  @override
  void dispose() {
    if (Get.isRegistered<AssetsController>(tag: _tag)) {
      Get.delete<AssetsController>(tag: _tag);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: widget.embedded
          ? null
          : FUIAppBar(
              title: l10n.assetsManagerTitle,
              leading: const Padding(
                padding: EdgeInsetsDirectional.only(start: 10),
                child: Center(child: ForumBackButton()),
              ),
              actions: [
                Obx(() {
                  final uploading = controller.isUploading.value;
                  final canUpload = controller.canUpload.value;
                  return FUIIconButton(
                    icon: ForumIcons.upload,
                    tooltip: canUpload
                        ? l10n.assetsUpload
                        : l10n.assetsUploadDenied,
                    loading: uploading,
                    onPressed: uploading || !canUpload
                        ? null
                        : () => pickAndUploadWithNotice(context, controller),
                  );
                }),
              ],
            ),
      body: Column(
        children: [
          Expanded(
            child: _AssetsBody(
              controller: controller,
              showHeaderTitle: widget.embedded,
              selectionEnabled: widget.selectionEnabled,
            ),
          ),
          if (widget.selectionEnabled)
            _AssetsFooter(
              controller: controller,
              onCancel: () => Navigator.of(context).maybePop(),
              onUseSelected: (file) {
                widget.onSelected?.call(file);
                if (widget.onSelected == null) {
                  Navigator.of(context).maybePop(file);
                }
              },
            ),
        ],
      ),
    );
  }
}

class _AssetsBody extends StatelessWidget {
  const _AssetsBody({
    required this.controller,
    required this.showHeaderTitle,
    required this.selectionEnabled,
  });

  final AssetsController controller;
  final bool showHeaderTitle;
  final bool selectionEnabled;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isLoading =
          controller.isInitialLoading.value && controller.files.isEmpty;

      return FUIRefresh(
        controller: controller.refreshController,
        onRefresh: controller.onRefresh,
        onLoad: controller.onLoad,
        refreshOnStart: false,
        refreshEnabled: !isLoading,
        loadEnabled: !isLoading,
        childBuilder: (context, physics) {
          return CustomScrollView(
            controller: controller.scrollController,
            scrollCacheExtent: const ScrollCacheExtent.pixels(320),
            physics: isLoading ? const NeverScrollableScrollPhysics() : physics,
            slivers: [
              SliverToBoxAdapter(
                child: _AssetsHeader(
                  controller: controller,
                  showTitle: showHeaderTitle,
                ),
              ),
              if (isLoading)
                const SliverPadding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
                  sliver: _AssetsLoadingGrid(),
                )
              else if (controller.files.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoticeWidget(
                    emoji: '🖼️',
                    title: AppLocalizations.of(context)!.assetsEmptyTitle,
                    tips: AppLocalizations.of(context)!.assetsEmptyTips,
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  sliver: _AssetsGrid(
                    controller: controller,
                    selectionEnabled: selectionEnabled,
                  ),
                ),
            ],
          );
        },
      );
    });
  }
}

class _AssetsHeader extends StatelessWidget {
  const _AssetsHeader({required this.controller, required this.showTitle});

  final AssetsController controller;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showTitle)
            Expanded(
              child: Text(
                l10n.assetsManagerTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            )
          else
            const Spacer(),
          const SizedBox(width: 12),
          Obx(() {
            final uploading = controller.isUploading.value;
            final canUpload = controller.canUpload.value;
            return Tooltip(
              message: canUpload ? l10n.assetsUpload : l10n.assetsUploadDenied,
              child: FUIButton(
                label: l10n.assetsUpload,
                icon: ForumIcons.upload,
                variant: FUIButtonVariant.secondary,
                small: true,
                loading: uploading,
                onPressed: uploading || !canUpload
                    ? null
                    : () => pickAndUploadWithNotice(context, controller),
              ),
            );
          }),
        ],
      ),
    );
  }
}

Future<void> pickAndUploadWithNotice(
  BuildContext context,
  AssetsController controller,
) async {
  final l10n = AppLocalizations.of(context)!;
  final result = await controller.pickAndUpload();
  if (!context.mounted || result == null) {
    return;
  }

  if (result) {
    SnackbarUtils.showSuccess(msg: l10n.assetsUploadSuccess);
  } else {
    // 服务端返回了具体原因（如格式不支持、超出大小）时一并展示。
    final detail = controller.lastUploadError;
    SnackbarUtils.showError(
      msg: detail == null || detail.isEmpty
          ? l10n.assetsUploadFailed
          : '${l10n.assetsUploadFailed}: $detail',
    );
  }
}

/// 文件网格：按行分组，tile 高度随图片真实比例自适应（不再固定 176）。
///
/// 同一行内的 tile 用 [IntrinsicHeight] 等高，图片区 [Expanded] 填充，
/// 因此行高 = 该行最高图片的高度，图片完整显示、不被裁切。
class _AssetsGrid extends StatelessWidget {
  const _AssetsGrid({required this.controller, required this.selectionEnabled});

  final AssetsController controller;
  final bool selectionEnabled;

  static const double _spacing = 12;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final count = math.max(2, math.min(6, (width / 164).floor()));
        final files = controller.files;
        final rowCount = (files.length / count).ceil();
        return SliverList.builder(
          itemCount: rowCount,
          itemBuilder: (context, row) {
            final start = row * count;
            final end = math.min(start + count, files.length);
            final rowFiles = files.sublist(start, end);
            final tiles = <Widget>[];
            for (var i = 0; i < count; i++) {
              if (i > 0) tiles.add(const SizedBox(width: _spacing));
              if (i < rowFiles.length) {
                final file = rowFiles[i];
                tiles.add(
                  Expanded(
                    child: Obx(() {
                      final selected =
                          controller.selectedFile.value?.id == file.id;
                      return RepaintBoundary(
                        child: _AssetTile(
                          controller: controller,
                          file: file,
                          selected: selectionEnabled && selected,
                          selectionEnabled: selectionEnabled,
                          onTap: selectionEnabled
                              ? () => controller.selectFile(file)
                              : null,
                        ),
                      );
                    }),
                  ),
                );
              } else {
                // 末行不足 count 个时用空白占位，保持列宽一致。
                tiles.add(const Expanded(child: SizedBox.shrink()));
              }
            }
            return Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : _spacing),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: tiles,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AssetTile extends StatelessWidget {
  const _AssetTile({
    required this.controller,
    required this.file,
    required this.selected,
    required this.selectionEnabled,
    required this.onTap,
  });

  final AssetsController controller;
  final UploadFileInfo file;
  final bool selected;
  final bool selectionEnabled;
  final VoidCallback? onTap;

  bool get _isImage => file.type.startsWith('image/');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = selected
        ? colorScheme.primary
        : colorScheme.outlineVariant.withValues(alpha: 0.72);

    return Material(
      color: colorScheme.surfaceContainerLowest,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: borderColor, width: selected ? 2 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 图片区不固定高度：图片按列宽等比缩放，高度随真实比例自适应；
            // 非图片文件给一个固定高度的占位。同行 tile 由外层
            // IntrinsicHeight 等高，信息区通过下方的 Spacer 贴底对齐。
            Stack(
              children: [
                _AssetPreview(file: file, isImage: _isImage),
                if (selectionEnabled)
                  PositionedDirectional(
                    top: 6,
                    end: 6,
                    child: AnimatedOpacity(
                      opacity: selected ? 1 : 0,
                      duration: const Duration(milliseconds: 120),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          color: colorScheme.onPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                PositionedDirectional(
                  bottom: 6,
                  end: 6,
                  child: _AssetActions(controller: controller, file: file),
                ),
              ],
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    file.baseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.assetsFileSize(file.humanSize),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 图片预览：按列宽等比缩放整张图片，不裁切、不压缩高度。
///
/// 服务端不返回图片宽高，因此先用 [ImageStreamListener] 解析真实尺寸，
/// 解析完成前以 1:1 占位，完成后用 [AspectRatio] 让高度随比例自适应。
class _AssetPreview extends StatefulWidget {
  const _AssetPreview({required this.file, required this.isImage});

  final UploadFileInfo file;
  final bool isImage;

  @override
  State<_AssetPreview> createState() => _AssetPreviewState();
}

class _AssetPreviewState extends State<_AssetPreview> {
  /// 已解析到的图片宽高比（width / height），null 表示尚未解析。
  double? _aspectRatio;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _AssetPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.url != widget.file.url ||
        oldWidget.isImage != widget.isImage) {
      _stopListening();
      _aspectRatio = null;
      _resolve();
    }
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  void _resolve() {
    if (!widget.isImage || widget.file.url.isEmpty) return;
    final url = widget.file.url;
    final provider = CachedNetworkImage.providerFor(
      url,
      cacheManager: CacheUtils.assetThumbCacheManager,
    );
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        final w = info.image.width;
        final h = info.image.height;
        if (!mounted || w <= 0 || h <= 0) return;
        final ratio = w / h;
        if (_aspectRatio != ratio) setState(() => _aspectRatio = ratio);
      },
      onError: (_, _) {},
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _stopListening() {
    final stream = _stream;
    final listener = _listener;
    if (stream != null && listener != null) {
      stream.removeListener(listener);
    }
    _stream = null;
    _listener = null;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (!widget.isImage || widget.file.url.isEmpty) {
      // 非图片文件：固定高度占位（与图片 1:1 占位高度接近，视觉上更整齐）。
      return AspectRatio(
        aspectRatio: 1,
        child: ColoredBox(
          color: colorScheme.surfaceContainerHighest,
          child: Center(
            child: Icon(
              Icons.insert_drive_file_outlined,
              color: colorScheme.onSurfaceVariant,
              size: 36,
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 160.0;
        final ratio = _aspectRatio ?? 1.0;
        final height = width / ratio;
        // 解码尺寸按显示尺寸取整，避免大图占用过多内存。
        final cacheWidth = math.min((width * dpr).round(), 720);
        final cacheHeight = math.min((height * dpr).round(), 720);
        return Semantics(
          label: AppLocalizations.of(context)!.assetsImagePreview,
          image: true,
          child: AspectRatio(
            aspectRatio: ratio,
            child: CachedNetworkImage(
              imageUrl: widget.file.url,
              cacheManager: CacheUtils.assetThumbCacheManager,
              fit: BoxFit.contain,
              width: double.infinity,
              height: double.infinity,
              cacheWidth: cacheWidth,
              cacheHeight: cacheHeight,
              placeholder: () => ColoredBox(
                color: colorScheme.surfaceContainerHighest,
                child: const Center(
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
              errorWidget: () => ColoredBox(
                color: colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AssetActions extends StatelessWidget {
  const _AssetActions({required this.controller, required this.file});

  final AssetsController controller;
  final UploadFileInfo file;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Obx(() {
            final deleting = controller.deletingIds.contains(file.id);
            return FUIIconButton(
              icon: FUIIcons.delete,
              tooltip: l10n.assetsDeleteFile,
              variant: FUIIconButtonVariant.danger,
              size: 34,
              iconSize: 18,
              loading: deleting,
              onPressed: file.canDelete && !deleting
                  ? () => _confirmDelete(context)
                  : null,
            );
          }),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await shared.SharedDialog.showConfirmDialog(
      context,
      title: l10n.assetsDeleteFile,
      content: l10n.assetsDeleteConfirm(file.baseName),
      cancelText: l10n.commonActionCancel,
      confirmText: l10n.commonActionConfirm,
      variant: shared.SharedDialogVariant.danger,
    );

    if (!confirmed) {
      return;
    }

    final ok = await controller.deleteFile(file);
    if (!context.mounted) {
      return;
    }

    if (ok) {
      SnackbarUtils.showSuccess(msg: l10n.assetsDeleteSuccess);
    } else {
      SnackbarUtils.showError(msg: l10n.assetsDeleteFailed);
    }
  }
}

class _AssetsFooter extends StatelessWidget {
  const _AssetsFooter({
    required this.controller,
    required this.onCancel,
    required this.onUseSelected,
  });

  final AssetsController controller;
  final VoidCallback onCancel;
  final ValueChanged<UploadFileInfo> onUseSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Obx(() {
            final selected = controller.selectedFile.value;
            return Row(
              children: [
                FUIButton(
                  label: l10n.assetsCancel,
                  variant: FUIButtonVariant.secondary,
                  small: true,
                  onPressed: onCancel,
                ),
                const Spacer(),
                FUIButton(
                  label: selected == null
                      ? l10n.assetsNoSelection
                      : l10n.assetsUseSelected,
                  small: true,
                  onPressed: selected == null
                      ? null
                      : () => onUseSelected(selected),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _AssetsLoadingGrid extends StatelessWidget {
  const _AssetsLoadingGrid();

  /// 骨架 tile 高度 = 1:1 图片占位 + 信息区（与真实 tile 加载前的形态一致）。
  static double _tileExtent(double tileWidth) => tileWidth + 56;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final count = math.max(2, math.min(6, (width / 164).floor()));
        final tileWidth =
            (width - _AssetsGrid._spacing * (count - 1)) / count;
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: count,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: _tileExtent(tileWidth),
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            return DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
            );
          }, childCount: count * 3),
        );
      },
    );
  }
}
