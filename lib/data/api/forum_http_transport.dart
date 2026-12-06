import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:codegrove/data/api/api_constants.dart';
import 'package:codegrove/utils/log_util.dart';
import 'package:codegrove/utils/setting_util.dart';
import 'package:codegrove/utils/storage_utils.dart' show SettingsStorageKeys;

abstract final class ForumHttpTransport {
  static const idleTimeout = Duration(seconds: 30);
  static const maxConnectionsPerHost = 6;
  static const jsonIsolateThreshold = 256 * 1024;

  /// TCP 连接超时。必须直接设在 [HttpClient] 上：Dio 的 `connectTimeout`
  /// 只覆盖到 socket 建立为止，而通过 HTTP 代理建立 HTTPS CONNECT 隧道的
  /// 握手阶段不受它约束——代理不响应时 Dart 会无限期等待（实测 > 240s）。
  static const connectTimeout = Duration(seconds: 10);

  static const requestTimeout = Duration(seconds: 10);

  /// 系统代理（环境变量 / Windows 注册表），进程内只解析一次。
  ///
  /// **必须异步解析**：原先用 `static final` 懒初始化 + `Process.runSync('reg')`，
  /// 首次创建 Dio 时会在 UI isolate 上同步启动子进程。`reg.exe` 若被杀软 /
  /// 组策略拦截或首次加载缓慢，整个事件循环会被冻结——窗口无法绘制、Dio 的
  /// `Future.timeout` 计时器也无法触发，表现为启动后长时间无响应且 10s 超时
  /// 形同虚设。现在改为：环境变量同步读取（零成本），注册表在后台异步查询。
  static String? _envProxy;
  static String? _registryProxy;
  static bool _registryProxyResolved = false;
  static Future<void>? _registryProxyTask;

  /// 当前生效的代理；`null` 表示直连。
  static String? get systemProxy => _registryProxy ?? _envProxy;

  /// 是否启用系统代理。默认 **关闭**：应用直接连接论坛。
  ///
  /// 背景：从某些终端（如带代理的 IDE / 沙箱）启动时，环境里可能带有
  /// `HTTPS_PROXY=http://127.0.0.1:xxxx`，这类本地代理只放行白名单域名，
  /// 对论坛域名的 CONNECT 隧道既不成功也不报错，导致首页一直停在
  /// 「正在同步主题列表」。只有用户在设置里显式打开时才跟随代理。
  static bool get useSystemProxy {
    final value = SettingsUtil.getValue(
      SettingsStorageKeys.useSystemProxy,
      defaultValue: false,
    );
    return value == true;
  }

  static Dio create({String? proxy, bool? useSystemProxy}) {
    final enabled = useSystemProxy ?? ForumHttpTransport.useSystemProxy;
    // 环境变量同步读取（零成本）；注册表查询放后台，不阻塞 UI isolate。
    _envProxy ??= _normalizeOrNull(_proxyFromEnvironment());
    if (enabled && proxy == null) _ensureRegistryProxyLoaded();
    final resolvedProxy = proxy ?? (enabled ? systemProxy : null);
    final dio = Dio(
      BaseOptions(
        headers: {
          'user-agent': ApiConstants.userAgent,
          'Accept-Encoding': 'gzip',
        },
        connectTimeout: requestTimeout,
        receiveTimeout: requestTimeout,
        contentType: Headers.jsonContentType,
        persistentConnection: true,
      ),
    );
    dio.transformer = FusedTransformer(
      contentLengthIsolateThreshold: jsonIsolateThreshold,
    );
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient()
          ..idleTimeout = idleTimeout
          ..maxConnectionsPerHost = maxConnectionsPerHost
          // 让代理 / 网络异常时能真正超时失败，而不是无限期挂起。
          ..connectionTimeout = connectTimeout;
        if (proxy != null && proxy.isNotEmpty) {
          client.findProxy = (_) => 'PROXY $proxy';
        } else if (enabled) {
          // 每次建连时动态读取：注册表结果稍后到达也能生效。
          client.findProxy = (_) {
            final current = systemProxy;
            return current == null || current.isEmpty
                ? 'DIRECT'
                : 'PROXY $current';
          };
        }
        return client;
      },
    );
    LogUtil.info(
      '[Http] transport created, proxy=${resolvedProxy ?? 'direct'} '
      '(env=${_envProxy ?? 'none'}, registry=${_registryProxy ?? 'none'}, '
      'enabled=$enabled)',
    );
    return dio;
  }

  /// 后台加载 Windows 注册表代理，进程内只执行一次。
  static Future<void> _ensureRegistryProxyLoaded() {
    if (_registryProxyResolved) return Future.value();
    return _registryProxyTask ??= () async {
      try {
        _registryProxy = _normalizeOrNull(await _queryWindowsProxy());
      } catch (e) {
        LogUtil.debug('[Http] registry proxy lookup failed: $e');
      } finally {
        _registryProxyResolved = true;
      }
    }();
  }

  static String? _normalizeOrNull(String? value) {
    if (value == null) return null;
    final normalized = _normalizeProxyHostPort(value);
    return (normalized == null || normalized.isEmpty) ? null : normalized;
  }

  static String? _proxyFromEnvironment() {
    final env = Platform.environment;
    for (final key in const [
      'HTTPS_PROXY',
      'https_proxy',
      'HTTP_PROXY',
      'http_proxy',
      'ALL_PROXY',
      'all_proxy',
    ]) {
      final value = env[key]?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  /// 异步查询注册表：使用 `Process.run` 而非 `runSync`，避免阻塞 UI isolate。
  static Future<String?> _queryWindowsProxy() async {
    if (!Platform.isWindows) return null;

    const keyPath =
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';
    final enabled = await Process.run('reg', [
      'query',
      keyPath,
      '/v',
      'ProxyEnable',
    ]).timeout(const Duration(seconds: 3));
    if (enabled.exitCode != 0 || !enabled.stdout.toString().contains('0x1')) {
      return null;
    }

    final proxy = await Process.run('reg', [
      'query',
      keyPath,
      '/v',
      'ProxyServer',
    ]).timeout(const Duration(seconds: 3));
    if (proxy.exitCode != 0) return null;

    for (final line in proxy.stdout.toString().split(RegExp(r'[\r\n]+'))) {
      if (!line.contains('ProxyServer')) continue;
      final parts = line.trim().split(RegExp(r'\s{2,}'));
      if (parts.length >= 3) return _extractWindowsProxyServer(parts.last);
    }
    return null;
  }

  static String? _extractWindowsProxyServer(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    if (!value.contains('=')) return value;

    final entries = value.split(';');
    for (final scheme in const ['https', 'http']) {
      for (final entry in entries) {
        final separator = entry.indexOf('=');
        if (separator <= 0) continue;
        final key = entry.substring(0, separator).trim().toLowerCase();
        final proxy = entry.substring(separator + 1).trim();
        if (key == scheme && proxy.isNotEmpty) return proxy;
      }
    }
    for (final entry in entries) {
      final separator = entry.indexOf('=');
      if (separator <= 0) continue;
      final proxy = entry.substring(separator + 1).trim();
      if (proxy.isNotEmpty) return proxy;
    }
    return null;
  }

  static String? _normalizeProxyHostPort(String value) {
    final proxy = value.trim();
    if (proxy.isEmpty) return null;
    final uri = Uri.tryParse(proxy);
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      return '${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
    }
    return proxy;
  }
}
