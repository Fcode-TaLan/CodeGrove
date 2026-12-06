import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Resolves the font family that the host operating system uses for its own UI,
/// so the app renders with the same typeface the user sees everywhere else.
///
/// Flutter does not expose "the system font" as a queryable value: when
/// [ThemeData.fontFamily] is null the engine falls back to a per-platform
/// default (Roboto on Android, `.SF UI` on Apple platforms, Segoe UI on
/// Windows, …) which is *not* necessarily what the OS shell uses. This helper
/// names the shell font explicitly per platform and provides a fallback chain
/// that ends in fonts guaranteed to ship with that OS.
class SystemFonts {
  const SystemFonts._();

  /// Primary font family for the current platform, or `null` when the engine
  /// default is already the right choice (mobile / web).
  static String? get fontFamily => resolve(defaultTargetPlatform, isWeb: kIsWeb);

  /// Ordered fallback chain for the current platform.
  static List<String> get fontFamilyFallback =>
      resolveFallback(defaultTargetPlatform, isWeb: kIsWeb);

  /// Pure resolver, exposed for tests.
  ///
  /// Returns `null` for platforms where the engine default already matches the
  /// system UI font (Android → Roboto, iOS/macOS → SF). Naming those explicitly
  /// would be redundant and, on Apple platforms, `.SF UI` is not a valid
  /// user-facing family name anyway.
  static String? resolve(TargetPlatform platform, {bool isWeb = false}) {
    if (isWeb) return null;
    switch (platform) {
      case TargetPlatform.windows:
        return 'Microsoft YaHei UI';
      case TargetPlatform.linux:
        // No single Linux system font exists; prefer the most common modern
        // desktop defaults. `fontFamilyFallback` covers distros that ship
        // neither (e.g. Ubuntu's own "Ubuntu" font is listed first there).
        return 'Noto Sans CJK SC';
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.fuchsia:
        return null;
    }
  }

  /// Pure resolver for the fallback chain, exposed for tests.
  ///
  /// The chain always ends with broad CJK-capable families so that mixed
  /// Latin/CJK text renders consistently even when the primary family is
  /// missing on a given machine.
  static List<String> resolveFallback(
    TargetPlatform platform, {
    bool isWeb = false,
  }) {
    if (isWeb) {
      return const <String>[
        'system-ui',
        '-apple-system',
        'Segoe UI',
        'Microsoft YaHei',
        'PingFang SC',
        'Noto Sans CJK SC',
        'sans-serif',
      ];
    }
    switch (platform) {
      case TargetPlatform.windows:
        // 微软雅黑 UI is the Windows shell font since Vista; the non-UI variant
        // and Segoe UI are guaranteed to be present on every supported build.
        return const <String>[
          'Microsoft YaHei UI',
          'Microsoft YaHei',
          'Segoe UI',
          'SimSun',
        ];
      case TargetPlatform.linux:
        // Ordered by likelihood on mainstream desktop distros: Ubuntu ships
        // "Ubuntu", GNOME/Fedora ship Cantarell, KDE/Arch ship Noto Sans.
        return const <String>[
          'Ubuntu',
          'Cantarell',
          'Noto Sans',
          'Noto Sans CJK SC',
          'Source Han Sans SC',
          'WenQuanYi Micro Hei',
          'DejaVu Sans',
        ];
      case TargetPlatform.macOS:
        return const <String>[
          '.AppleSystemUIFont',
          'PingFang SC',
          'Hiragino Sans GB',
          'Helvetica Neue',
        ];
      case TargetPlatform.iOS:
        return const <String>[
          '.AppleSystemUIFont',
          'PingFang SC',
          'Hiragino Sans GB',
        ];
      case TargetPlatform.android:
        // Roboto for Latin + Noto Sans CJK for Chinese ship with AOSP; vendor
        // ROMs (MIUI / HarmonyOS / ColorOS) layer their own fonts on top via
        // fontconfig aliases, which the engine honours through these names.
        return const <String>[
          'Roboto',
          'Noto Sans CJK SC',
          'Noto Sans SC',
          'Source Han Sans SC',
          'sans-serif',
        ];
      case TargetPlatform.fuchsia:
        return const <String>['Roboto', 'Noto Sans CJK SC'];
    }
  }
}
