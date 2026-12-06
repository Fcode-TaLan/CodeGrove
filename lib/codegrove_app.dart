import 'package:fin_ui/fin_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:nil/nil.dart';
import 'package:codegrove/app/local_controller.dart';
import 'package:codegrove/l10n/app_localizations.dart';
import 'package:codegrove/pages/splash/view.dart';
import 'package:codegrove/utils/setting_util.dart';
import 'package:codegrove/utils/storage_utils.dart';
import 'package:codegrove/utils/system_fonts.dart';

class CodeGroveApp extends StatelessWidget {
  const CodeGroveApp({super.key});

  @override
  Widget build(BuildContext context) {
    final localeController = Get.find<LocaleController>();
    final theme = SettingsUtil.currentTheme;
    final customAccent = theme == AppTheme.dynamic
        ? null
        : _accentFromTheme(theme);

    return Obx(() {
      final selectedLocale = localeController.locale;
      return FuiDynamicThemeBuilder(
        useSystemAccent: theme == AppTheme.dynamic,
        lightAccent: customAccent?.light,
        darkAccent: customAccent?.dark,
        builder: (context, lightTheme, darkTheme) {
          // Use the host OS's own UI font (微软雅黑 on Windows, PingFang on
          // Apple platforms, …) instead of the engine's generic default.
          final systemFonts = _applySystemFonts(lightTheme, darkTheme);
          return GetMaterialApp(
            title: 'CodeGrove',
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            locale: selectedLocale,
            localeResolutionCallback: (locale, supportedLocales) {
              if (selectedLocale != null) {
                return selectedLocale;
              }
              if (locale == null) {
                return const Locale('en');
              }
              final normalized = LocaleController.normalizeSupported(locale);
              if (normalized != null) {
                return normalized;
              }
              return const Locale('en');
            },
            scrollBehavior: FuiTheme.scrollBehavior,
            useInheritedMediaQuery: true,
            themeMode: SettingsUtil.currentThemeMode,
            theme: systemFonts.light,
            darkTheme: systemFonts.dark,
            home: const SplashScreen(),
            builder: (context, child) {
              if (child == null) {
                return nil;
              }
              final mediaQuery = MediaQuery.of(context);
              final textScaleFactor = SettingsUtil.getValue(
                SettingsStorageKeys.textScaleFactor,
                defaultValue: 1.0,
              );
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: TextScaler.linear(
                    mediaQuery.textScaler.scale(textScaleFactor),
                  ),
                ),
                child: child,
              );
            },
          );
        },
      );
    });
  }
}

({FuiAccent light, FuiAccent dark}) _accentFromTheme(AppTheme theme) {
  return (
    light: FuiAccent.fromColorScheme(
      ColorScheme.fromSeed(
        seedColor: theme.seedColor,
        brightness: Brightness.light,
      ),
    ),
    dark: FuiAccent.fromColorScheme(
      ColorScheme.fromSeed(
        seedColor: theme.seedColor,
        brightness: Brightness.dark,
      ),
    ),
  );
}

/// Rewrites both themes so every text style resolves through the host OS's
/// system font (and its fallback chain).
///
/// [ThemeData.copyWith] does not expose `fontFamily`, but that is fine: the
/// constructor only uses it to `apply` the family onto the default text themes
/// (see `theme_data.dart`), and Material's `Scaffold`/`Material` ancestors
/// build `DefaultTextStyle` from `textTheme.bodyMedium`. Overriding both text
/// themes therefore covers widgets that read `Theme.of(context).textTheme.*`
/// *and* plain `Text` widgets that inherit from `DefaultTextStyle`.
({ThemeData light, ThemeData dark}) _applySystemFonts(
  ThemeData light,
  ThemeData dark,
) {
  final family = SystemFonts.fontFamily;
  final fallback = SystemFonts.fontFamilyFallback;
  ThemeData apply(ThemeData theme) => theme.copyWith(
    textTheme: theme.textTheme.apply(
      fontFamily: family,
      fontFamilyFallback: fallback,
    ),
    primaryTextTheme: theme.primaryTextTheme.apply(
      fontFamily: family,
      fontFamilyFallback: fallback,
    ),
  );
  return (light: apply(light), dark: apply(dark));
}
