import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  AppColors._();

  static const background = Color(0xFFF8FBFD);
  static const surface = Color(0xFFF7F9FB);
  static const card = Color(0xFFF2F4F6);
  static const chipMuted = Color(0xFFECEEF0);
  static const navy = Color(0xFF0F2A4A);
  static const navyDark = Color(0xFF00152F);
  static const navyPromo = Color(0xFF132D43);
  static const navyIconBg = Color(0xFF102B4B);
  static const mint = Color(0xFF71F8E4);
  static const mintText = Color(0xFF00201C);
  static const mintTint = Color(0x4D4FDBC8);
  static const activeBlue = Color(0xFF1974FF);
  static const softBlue = Color(0xFFD4E3FF);
  static const softSlate = Color(0xFFD3E5F1);
  static const softSlateText = Color(0xFF384953);
  static const textPrimary = Color(0xFF191C1E);
  static const textSecondary = Color(0xFF43474E);
  static const textLink = Color(0xFF485F82);
  static const textMuted = Color(0xFF74777F);
  static const border = Color(0xFFE4E7EB);
  static const success = Color(0xFF10B981);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFDC2626);
  static const white = Colors.white;
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      primary: AppColors.navy,
      secondary: AppColors.mint,
      surface: AppColors.background,
    ),
  );

  final interFamily = GoogleFonts.inter().fontFamily;

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: interFamily,
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,
      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.navy, width: 1.5),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.navyDark,
        foregroundColor: AppColors.white,
        elevation: 0,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
  );
}
