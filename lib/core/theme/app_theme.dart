import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Design tokens. Monochrome UI with one orange accent.
class AppColors {
  AppColors._();

  static const accent = Color(0xFFFF6700);
  static const danger = Color(0xFFE5484D);
  static const success = Color(0xFF30A46C);

  static const grey100 = Color(0xFFF3F4F6);
  static const grey200 = Color(0xFFE2E4E9);
  static const grey300 = Color(0xFFDBDBDB);
  static const grey400 = Color(0xFFB6B6B6);
  static const grey500 = Color(0xFF8C8C8C);
  static const grey600 = Color(0xFF6B7280);
  static const grey700 = Color(0xFF4B4B4B);
  static const grey800 = Color(0xFF262626);
  static const grey900 = Color(0xFF111111);
  static const grey950 = Color(0xFF0A0A0A);
}

/// Theme-aware colours, so widgets never hardcode light/dark values.
extension AppThemeContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;

  Color get foreground => isDark ? AppColors.grey100 : AppColors.grey900;
  Color get background => isDark ? AppColors.grey950 : Colors.white;

  /// Secondary text (timestamps, captions).
  Color get muted => AppColors.grey500;

  /// Subtle fills (chips, inputs, placeholders).
  Color get subtle => isDark ? AppColors.grey900 : AppColors.grey100;

  /// Hairline borders and dividers.
  Color get hairline => isDark ? AppColors.grey800 : AppColors.grey200;
}

class AppTheme {
  AppTheme._();

  static const _font = 'Poppins';

  static ThemeData light = _build(Brightness.light);
  static ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? AppColors.grey950 : Colors.white;
    final fg = isDark ? AppColors.grey100 : AppColors.grey900;
    final hairline = isDark ? AppColors.grey800 : AppColors.grey200;
    final subtle = isDark ? AppColors.grey900 : AppColors.grey100;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: fg,
      onPrimary: bg,
      secondary: AppColors.accent,
      onSecondary: Colors.white,
      error: AppColors.danger,
      onError: Colors.white,
      surface: bg,
      onSurface: fg,
      surfaceContainerHighest: subtle,
      outline: hairline,
      outlineVariant: hairline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: _font,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: fg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: _font,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
        systemOverlayStyle: (isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
      ),
      dividerTheme: DividerThemeData(color: hairline, thickness: 0.5, space: 0.5),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? AppColors.grey900 : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: fg,
        contentTextStyle: TextStyle(fontFamily: _font, color: bg, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: AppColors.grey500),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: fg, width: 1.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.2),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: fg,
        unselectedLabelColor: AppColors.grey500,
        indicatorColor: fg,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: hairline,
        labelStyle: const TextStyle(fontFamily: _font, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontFamily: _font),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? bg : AppColors.grey400,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? fg : subtle,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: fg),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
      ),
    );
  }
}

/// Light / dark / system, persisted.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'themeMode';

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = ThemeMode.values.firstWhere(
      (m) => m.name == prefs.getString(_key),
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
