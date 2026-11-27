import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Text styles. Plus Jakarta Sans is bundled in assets/fonts.
abstract final class AppText {
  static const family = 'PlusJakartaSans';

  static const hero = TextStyle(
      fontFamily: family,
      fontSize: 30,
      height: 1.18,
      fontWeight: FontWeight.w800,
      color: Colors.white,
      letterSpacing: -0.5);
  static const h1 = TextStyle(
      fontFamily: family,
      fontSize: 26,
      height: 1.22,
      fontWeight: FontWeight.w800,
      color: AppColors.text,
      letterSpacing: -0.3);
  static const h2 = TextStyle(
      fontFamily: family,
      fontSize: 21,
      height: 1.27,
      fontWeight: FontWeight.w700,
      color: AppColors.text,
      letterSpacing: -0.2);
  static const h3 = TextStyle(
      fontFamily: family,
      fontSize: 17,
      height: 1.3,
      fontWeight: FontWeight.w700,
      color: AppColors.text);
  static const title = TextStyle(
      fontFamily: family,
      fontSize: 15.5,
      height: 1.35,
      fontWeight: FontWeight.w700,
      color: AppColors.text);
  static const body = TextStyle(
      fontFamily: family,
      fontSize: 15,
      height: 1.55,
      fontWeight: FontWeight.w400,
      color: AppColors.body);
  static const bodyStrong = TextStyle(
      fontFamily: family,
      fontSize: 15,
      height: 1.5,
      fontWeight: FontWeight.w600,
      color: AppColors.text);
  static const small = TextStyle(
      fontFamily: family,
      fontSize: 13,
      height: 1.45,
      fontWeight: FontWeight.w400,
      color: AppColors.muted);
  static const label = TextStyle(
      fontFamily: family,
      fontSize: 11.5,
      height: 1.3,
      fontWeight: FontWeight.w700,
      color: AppColors.muted,
      letterSpacing: 0.8);
  static const button = TextStyle(
      fontFamily: family,
      fontSize: 16,
      height: 1.25,
      fontWeight: FontWeight.w700);

  static TextTheme get textTheme => const TextTheme(
        displayLarge: hero,
        headlineLarge: h1,
        headlineMedium: h2,
        headlineSmall: h3,
        titleLarge: h3,
        titleMedium: title,
        titleSmall: bodyStrong,
        bodyLarge: body,
        bodyMedium: body,
        bodySmall: small,
        labelLarge: button,
        labelMedium: label,
        labelSmall: label,
      );
}
