/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:codegrove/app/forum_icons.dart';
import 'package:codegrove/app/forum_page_head.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/media_embed.dart';
import 'package:codegrove/utils/snackbar_utils.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 应用内媒体播放页。
///
/// 承载帖子正文里由 fof/formatting / liufencn-mediaembed 生成的 iframe
/// 播放器（B 站、AcFun、腾讯视频、网易云音乐、西瓜视频、YouTube 等）。
///
/// 设计要点：
/// - 整页 WebView，播放器按原始宽高比放在顶部，下方是操作区。
///   Windows / Linux 的 `webview_win_floating` 把原生 WebView 直接叠在
///   Flutter 窗口上，Flutter 组件不能盖在它上面，所以**不要**把任何
///   Flutter 组件叠在播放器区域内；操作区放在播放器下方即可。
/// - 底部按钮按平台切换：移动端（Android / iOS / 鸿蒙）优先唤起对应
///   App（目前仅 B 站有深链），失败回退浏览器；桌面端直接打开浏览器。
class MediaEmbedPage extends StatefulWidget {
  const MediaEmbedPage({
    super.key,
    required this.info,
    this.embedded = false,
  });

  final MediaEmbedInfo info;

  /// 是否嵌在分栏次级面板 / 对话框中（由 [FuiNavigation.openDetail] 打开）。
  final bool embedded;

  @override
  State<MediaEmbedPage> createState() => _MediaEmbedPageState();
}

class _MediaEmbedPageState extends State<MediaEmbedPage> {
  WebViewController? _controller;
  bool _loading = true;
  bool _failed = false;
  bool _opening = false;

  /// WebView 是否可用。Windows 需要 WebView2 运行时，Linux 需要
  /// webkit2gtk-4.1；缺失时直接显示错误态并引导外部打开。
  bool _webViewSupported = true;

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  Future<void> _initWebView() async {
    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageStarted: (_) {
              if (!mounted) return;
              setState(() {
                _loading = true;
                _failed = false;
              });
            },
            onPageFinished: (_) {
              if (!mounted) return;
              setState(() => _loading = false);
            },
            onWebResourceError: (error) {
              // 只关心主框架失败；播放器内部的子资源错误（广告、统计等）
              // 不应该让整个页面进入错误态。
              if (error.isForMainFrame == false) return;
              LogUtil.errorE(
                '[MediaEmbed] WebView error: ${error.url} '
                '(${error.errorCode}) ${error.description}',
                error,
                StackTrace.current,
              );
              if (!mounted) return;
              setState(() {
                _loading = false;
                _failed = true;
              });
            },
            onHttpError: (error) {
              if (error.request?.uri.toString() != widget.info.src) return;
              final code = error.response?.statusCode ?? 0;
              if (code < 400) return;
              if (!mounted) return;
              setState(() {
                _loading = false;
                _failed = true;
              });
            },
          ),
        );
      _controller = controller;
      await controller.loadRequest(Uri.parse(widget.info.src));
    } catch (e, st) {
      // 典型场景：Windows 未安装 WebView2 运行时。
      LogUtil.errorE('[MediaEmbed] WebView unavailable', e, st);
      if (!mounted) return;
      setState(() {
        _webViewSupported = false;
        _loading = false;
        _failed = true;
      });
    }
  }

  void _reload() {
    final controller = _controller;
    if (controller == null) {
      setState(() {
        _failed = false;
        _loading = true;
        _webViewSupported = true;
      });
      _initWebView();
      return;
    }
    setState(() {
      _failed = false;
      _loading = true;
    });
    controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    final siteName = mediaSiteLabel(widget.info.site, l10n);

    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FUITokens.gap12,
                FUITokens.gap8,
                FUITokens.gap12,
                FUITokens.gap12,
              ),
              child: ForumPageHead(
                title: l10n.mediaEmbedTitle,
                subtitle: siteName,
                onNavigationPressed: widget.embedded
                    ? () => FuiNavigation.closeCurrent(context)
                    : null,
              ),
            ),
            _buildPlayer(context),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  FUITokens.gap16,
                  FUITokens.gap16,
                  FUITokens.gap16,
                  FUITokens.gap16 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildOpenButton(context, siteName),
                    const SizedBox(height: FUITokens.gap12),
                    Text(
                      l10n.mediaEmbedHint(siteName),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayer(BuildContext context) {
    final colors = context.colors;
    final controller = _controller;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: FUITokens.gap16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FUITokens.radiusLg),
        child: ColoredBox(
          color: Colors.black,
          child: AspectRatio(
            aspectRatio: widget.info.aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (controller != null && _webViewSupported)
                  WebViewWidget(controller: controller),
                if (_loading && !_failed)
                  const Center(
                    child: SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                if (_failed)
                  ColoredBox(
                    color: colors.surfaceAlt,
                    child: _buildError(context),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FUITokens.gap16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _webViewSupported ? ForumIcons.error : ForumIcons.warning,
              size: 32,
              color: colors.textSecondary,
            ),
            const SizedBox(height: FUITokens.gap8),
            Text(
              _webViewSupported
                  ? l10n.mediaEmbedLoadFailed
                  : l10n.mediaEmbedUnsupported,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: FUITokens.gap12),
            Wrap(
              spacing: FUITokens.gap8,
              runSpacing: FUITokens.gap8,
              alignment: WrapAlignment.center,
              children: [
                if (_webViewSupported)
                  FUIButton(
                    label: l10n.commonActionRetry,
                    icon: ForumIcons.refresh,
                    small: true,
                    variant: FUIButtonVariant.secondary,
                    onPressed: _reload,
                  ),
                FUIButton(
                  label: l10n.mediaEmbedOpenInBrowser,
                  icon: ForumIcons.openInBrowser,
                  small: true,
                  variant: FUIButtonVariant.secondary,
                  onPressed: _opening ? null : _openExternal,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 底部主按钮：移动端且站点有 App 深链时显示「在 xx App 中打开」，
  /// 否则显示「在浏览器中打开」。
  Widget _buildOpenButton(BuildContext context, String siteName) {
    final l10n = AppLocalizations.of(context)!;
    final appUri = _isMobilePlatform
        ? bilibiliAppUri(widget.info.pageUrl)
        : null;

    if (appUri != null) {
      return FUIButton(
        label: l10n.mediaEmbedOpenInApp(siteName),
        icon: ForumIcons.openInApp,
        fullWidth: true,
        loading: _opening,
        onPressed: _opening ? null : () => _openInApp(appUri),
      );
    }

    return FUIButton(
      label: l10n.mediaEmbedOpenInBrowser,
      icon: ForumIcons.openInBrowser,
      fullWidth: true,
      loading: _opening,
      onPressed: _opening || widget.info.pageUrl == null
          ? null
          : _openExternal,
    );
  }

  static bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _openInApp(String appUri) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _opening = true);
    try {
      final uri = Uri.parse(appUri);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        // 未安装对应 App：回退到浏览器打开网页版。
        await _openExternal();
      }
    } catch (e, st) {
      LogUtil.errorE('[MediaEmbed] Failed to launch app: $appUri', e, st);
      if (mounted) {
        SnackbarUtils.showError(msg: l10n.mediaEmbedOpenFailed);
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _openExternal() async {
    final l10n = AppLocalizations.of(context)!;
    final target = widget.info.pageUrl ?? widget.info.src;
    setState(() => _opening = true);
    try {
      final ok = await launchUrlString(
        target,
        mode: LaunchMode.externalApplication,
      );
      if (!ok && mounted) {
        SnackbarUtils.showError(msg: l10n.mediaEmbedOpenFailed);
      }
    } catch (e, st) {
      LogUtil.errorE('[MediaEmbed] Failed to open: $target', e, st);
      if (mounted) {
        SnackbarUtils.showError(msg: l10n.mediaEmbedOpenFailed);
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }
}

/// 站点的本地化名称，用于卡片与播放页副标题。
String mediaSiteLabel(MediaSite site, AppLocalizations l10n) {
  return switch (site) {
    MediaSite.bilibili => l10n.mediaSiteBilibili,
    MediaSite.acfun => l10n.mediaSiteAcfun,
    MediaSite.qqVideo => l10n.mediaSiteQqVideo,
    MediaSite.music163 => l10n.mediaSiteMusic163,
    MediaSite.ixigua => l10n.mediaSiteIxigua,
    MediaSite.youtube => l10n.mediaSiteYoutube,
    MediaSite.vimeo => l10n.mediaSiteVimeo,
    MediaSite.generic => l10n.mediaSiteGeneric,
  };
}
