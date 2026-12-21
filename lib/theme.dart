import 'package:flutter/material.dart';

/// Palet warna resmi RecordDay.
class AppColors {
  AppColors._();

  static const Color white = Color(0xFFFFFFFF);
  static const Color blue = Color(0xFF2196F3);
  static const Color darkBlue = Color(0xFF1565C0);
  static const Color recRed = Color(0xFFFF0000);
  static const Color ink = Color(0xFF102A43);
  static const Color inkSoft = Color(0xFF627D98);
  static const Color sky = Color(0xFFEAF3FF);
  static const Color skySoft = Color(0xFFF7FBFF);
  static const Color line = Color(0xFFE3EDF9);
  static const Color mint = Color(0xFFE7F8F0);
  static const Color mintInk = Color(0xFF2BB673);
  static const Color peach = Color(0xFFFFEFE9);
  static const Color peachInk = Color(0xFFFF7A59);
  static const Color lilac = Color(0xFFF0ECFF);
  static const Color lilacInk = Color(0xFF8B6BFF);
  static const Color lemon = Color(0xFFFFF6DF);
  static const Color lemonInk = Color(0xFFF2A900);
}

class AppTheme {
  AppTheme._();

  static const double radius = 22;

  static ThemeData get light {
    final ColorScheme scheme = ColorScheme.fromSeed(seedColor: AppColors.blue).copyWith(
      primary: AppColors.blue,
      secondary: AppColors.darkBlue,
      surface: AppColors.white,
      error: AppColors.recRed,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.skySoft,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.ink,
        titleTextStyle: TextStyle(color: AppColors.ink, fontSize: 20, fontWeight: FontWeight.w800),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, height: 1.1, color: AppColors.ink),
        headlineMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.15, color: AppColors.ink),
        titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
        titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
        bodyMedium: TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.inkSoft),
        bodySmall: TextStyle(fontSize: 12, color: AppColors.inkSoft),
        labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: TextStyle(color: Colors.white),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.blue,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: AppColors.line),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: AppColors.blue,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(100),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
    );
  }
}
