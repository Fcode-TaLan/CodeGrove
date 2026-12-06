/*
 * @Author: F_code
 * @LastEditors: F_code
 * Copyright (c) 2026 by CodeGrove, All Rights Reserved.
 */

/// 帖子正文中的媒体嵌入（fof/formatting + liufencn/flarum-mediaembed）。
///
/// 两个扩展都基于 s9e/TextFormatter 的 MediaEmbed 插件，服务端把链接渲染成
/// `<span data-s9e-mediaembed="<siteId>" …><span …><iframe src="…"></iframe>
/// </span></span>`。客户端拿不到「扩展是否启用」的标志（`/api` 根属性里没有
/// 对应字段），只能靠解析这段 HTML 本身来识别。
///
/// 本文件是纯 Dart（不依赖 Flutter），可在 isolate 中运行。
library;

/// 已知的嵌入站点。
///
/// `liufencn-mediaembed` 额外注册了 5 个国内站点；s9e 内置站点
/// （YouTube、Vimeo、Spotify…）走同一个 `data-s9e-mediaembed` 标记，
/// 这里只对常见的几个给出专门标识，其余统一归为 [MediaSite.generic]。
enum MediaSite {
  bilibili,
  acfun,
  qqVideo,
  music163,
  ixigua,
  youtube,
  vimeo,
  generic,
}

/// 嵌入内容的媒体类型，决定卡片图标与播放页的宽高比。
enum MediaKind { video, audio }

/// 从一段嵌入 HTML 中提取出的信息。
class MediaEmbedInfo {
  const MediaEmbedInfo({
    required this.src,
    required this.site,
    required this.kind,
    required this.aspectRatio,
    required this.pageUrl,
  });

  /// iframe 的绝对地址（已补全协议）。
  final String src;

  /// 来源站点。
  final MediaSite site;

  /// 视频 / 音频。
  final MediaKind kind;

  /// 播放器宽高比（宽 / 高）。
  final double aspectRatio;

  /// 原始内容页地址（用于「在浏览器中打开 / 在 App 中打开」）。
  /// 无法从 iframe 地址反推时为 null。
  final String? pageUrl;
}

/// 从 `<iframe src>` 解析嵌入信息。
///
/// [rawSrc] 是 HTML 里的原始值，可能是 `//player.bilibili.com/…` 这种
/// 协议相对地址；[baseScheme] 用于补全协议（通常取论坛地址的 scheme）。
/// [siteId] 是 `data-s9e-mediaembed` 属性值，没有时传 null。
MediaEmbedInfo? parseMediaEmbed({
  required String rawSrc,
  required String baseScheme,
  String? siteId,
  int? width,
  int? height,
}) {
  final src = _absolutize(rawSrc.trim(), baseScheme);
  if (src.isEmpty) return null;

  final uri = Uri.tryParse(src);
  if (uri == null || uri.host.isEmpty) return null;
  final host = uri.host.toLowerCase();

  final site = _siteFrom(siteId: siteId, host: host);
  final kind = site == MediaSite.music163 && uri.queryParameters['type'] == '1'
      ? MediaKind.audio
      : MediaKind.video;

  return MediaEmbedInfo(
    src: src,
    site: site,
    kind: kind,
    aspectRatio: _aspectFor(site: site, kind: kind, width: width, height: height),
    pageUrl: _pageUrlFor(site: site, uri: uri),
  );
}

/// 从 `data-s9e-mediaembed` 属性值与 iframe host 推断站点。
MediaSite _siteFrom({String? siteId, required String host}) {
  switch (siteId?.toLowerCase()) {
    case 'bilibili':
      return MediaSite.bilibili;
    case 'acfun':
      return MediaSite.acfun;
    case 'qqvideo':
      return MediaSite.qqVideo;
    case 'music163':
      return MediaSite.music163;
    case 'ixigua':
      return MediaSite.ixigua;
    case 'youtube':
      return MediaSite.youtube;
    case 'vimeo':
      return MediaSite.vimeo;
  }

  if (host.endsWith('bilibili.com')) return MediaSite.bilibili;
  if (host.endsWith('acfun.cn')) return MediaSite.acfun;
  if (host.endsWith('v.qq.com')) return MediaSite.qqVideo;
  if (host.endsWith('music.163.com')) return MediaSite.music163;
  if (host.endsWith('ixigua.com')) return MediaSite.ixigua;
  if (host.endsWith('youtube.com') || host.endsWith('youtube-nocookie.com')) {
    return MediaSite.youtube;
  }
  if (host.endsWith('vimeo.com')) return MediaSite.vimeo;
  return MediaSite.generic;
}

/// 各站点播放器的默认宽高比。
///
/// 优先使用 HTML 上的 `width` / `height`（s9e 会把站点模板尺寸写进
/// 外层 span 的 `style`，但 iframe 自身没有这两个属性，所以大多数情况
/// 走默认值）。
double _aspectFor({
  required MediaSite site,
  required MediaKind kind,
  int? width,
  int? height,
}) {
  if (width != null && height != null && width > 0 && height > 0) {
    return width / height;
  }
  if (kind == MediaKind.audio) return 640 / 155;
  return switch (site) {
    MediaSite.qqVideo => 760 / 450,
    MediaSite.music163 => 640 / 450,
    _ => 16 / 9,
  };
}

/// 把 iframe 播放器地址反推为原始内容页地址。
///
/// 这样「在浏览器中打开 / 在 B 站 App 中打开」能跳到用户真正想看的页面，
/// 而不是把一个嵌入播放器 URL 丢给浏览器。
String? _pageUrlFor({required MediaSite site, required Uri uri}) {
  switch (site) {
    case MediaSite.bilibili:
      final bvid = uri.queryParameters['bvid'];
      if (bvid != null && bvid.isNotEmpty) {
        final page = uri.queryParameters['p'];
        final suffix = page != null && page != '1' ? '?p=$page' : '';
        return 'https://www.bilibili.com/video/$bvid$suffix';
      }
      final aid = uri.queryParameters['aid'];
      if (aid != null && aid.isNotEmpty) {
        return 'https://www.bilibili.com/video/av$aid';
      }
      return null;
    case MediaSite.acfun:
      // //www.acfun.cn/player/ac123456
      final match = RegExp(r'/player/ac(\d+)').firstMatch(uri.path);
      return match == null
          ? null
          : 'https://www.acfun.cn/v/ac${match.group(1)}';
    case MediaSite.qqVideo:
      final vid = uri.queryParameters['vid'];
      return vid == null || vid.isEmpty
          ? null
          : 'https://v.qq.com/x/page/$vid.html';
    case MediaSite.music163:
      final id = uri.queryParameters['id'];
      final type = uri.queryParameters['type'];
      if (id == null || id.isEmpty) return null;
      return switch (type) {
        '1' => 'https://music.163.com/#/song?id=$id',
        '2' => 'https://music.163.com/#/playlist?id=$id',
        '3' => 'https://music.163.com/#/album?id=$id',
        _ => 'https://music.163.com/#/song?id=$id',
      };
    case MediaSite.ixigua:
      // https://www.ixigua.com/iframe/123456?autoPlay=0
      final match = RegExp(r'/iframe/(\d+)').firstMatch(uri.path);
      return match == null
          ? null
          : 'https://www.ixigua.com/${match.group(1)}';
    case MediaSite.youtube:
      // https://www.youtube-nocookie.com/embed/VIDEO_ID
      final match = RegExp(r'/embed/([\w-]+)').firstMatch(uri.path);
      return match == null
          ? null
          : 'https://www.youtube.com/watch?v=${match.group(1)}';
    case MediaSite.vimeo:
      final match = RegExp(r'/video/(\d+)').firstMatch(uri.path);
      return match == null
          ? null
          : 'https://vimeo.com/${match.group(1)}';
    case MediaSite.generic:
      return null;
  }
}

/// B 站移动端 App 的深链（`bilibili://video/BV…`）。
///
/// 仅在 Android / iOS / 鸿蒙上有意义；桌面端没有 B 站客户端可唤起，
/// 调用方应改用浏览器打开。
String? bilibiliAppUri(String? pageUrl) {
  if (pageUrl == null) return null;
  final uri = Uri.tryParse(pageUrl);
  if (uri == null) return null;
  final match = RegExp(r'/video/(BV[\w]+|av\d+)').firstMatch(uri.path);
  if (match == null) return null;
  return 'bilibili://video/${match.group(1)}';
}

String _absolutize(String source, String baseScheme) {
  if (source.isEmpty) return '';
  if (source.startsWith('//')) {
    final scheme = baseScheme.isEmpty ? 'https' : baseScheme;
    return '$scheme:$source';
  }
  return source;
}
