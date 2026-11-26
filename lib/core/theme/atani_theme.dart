import 'package:flutter/material.dart';

abstract final class AtaniTheme {
  // ATANI palette: vibrant marketplace colour system inspired by the reference.
  static const green = Color(0xFF2AA66F); // Primary action
  static const darkGreen = Color(0xFF111817); // Dark navigation and headings
  static const paleGreen = Color(0xFFDDF3E8); // Secondary green
  static const coral = Color(0xFFE45B67); // Accent and alerts
  static const palePeach = Color(0xFFFFEFF1);
  static const sunshine = Color(0xFFF4B942); // Rating and promo
  static const paleBlue = Color(0xFFE9EEF2);
  static const blue = Color(0xFF2F6F8A);
  static const lavender = Color(0xFFF2F3F4);
  static const background = Color(0xFFEEF1F3);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF111817); // Text
  static const muted = Color(0xFF6C7477);
  static const border = Color(0xFFDDE4E7);
  static const success = Color(0xFF2AA66F);
  static const error = Color(0xFFD95C5C);
  static const radiusSm = 12.0;
  static const radiusMd = 18.0;
  static const radiusLg = 24.0;

  static ThemeData get data => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          primary: green,
          surface: surface,
        ),
        fontFamily: 'Roboto',
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
              fontSize: 30,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7,
              fontFamily: 'serif'),
          headlineMedium: TextStyle(
              fontSize: 24,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -.35,
              fontFamily: 'serif'),
          headlineSmall: TextStyle(
              fontSize: 20,
              height: 1.2,
              fontWeight: FontWeight.w700,
              letterSpacing: -.25,
              fontFamily: 'serif'),
          titleLarge: TextStyle(
              fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -.2),
          bodyLarge: TextStyle(fontSize: 14, height: 1.4),
          bodyMedium: TextStyle(fontSize: 13, height: 1.4),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: surface,
          foregroundColor: ink,
          elevation: 0,
          centerTitle: false,
          surfaceTintColor: Colors.transparent,
          titleTextStyle:
              TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w800),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 51),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radiusMd)),
            textStyle:
                const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: darkGreen,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radiusMd)),
            side: const BorderSide(color: border),
            textStyle:
                const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: surface,
          indicatorColor: paleGreen,
          elevation: 0,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
                color:
                    states.contains(WidgetState.selected) ? darkGreen : muted,
                fontSize: 10,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.w700
                    : FontWeight.w500,
              )),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface,
          hintStyle: const TextStyle(color: muted, fontSize: 13),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusMd),
            borderSide: const BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusMd),
            borderSide: const BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusMd),
            borderSide: const BorderSide(color: green, width: 1.4),
          ),
        ),
      );

  static List<BoxShadow> get shadow => [
        BoxShadow(
          color: const Color(0xFF18331F).withValues(alpha: .07),
          blurRadius: 22,
          offset: const Offset(0, 7),
        ),
      ];
}
