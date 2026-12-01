import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder; // no longer re-exported by material.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_typography.dart';

abstract final class AppRadii {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 18.0;
  static const xl = 24.0;

  /// Buttons and form fields.
  static const control = 16.0;
}

abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

abstract final class AppShadows {
  static const sm = [
    BoxShadow(color: Color(0x0F101828), blurRadius: 14, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
  ];
  static const md = [
    BoxShadow(color: Color(0x14101828), blurRadius: 14, offset: Offset(0, 4))
  ];
}

/// Page transitions: native on each platform (Cupertino slide on iOS, Zoom-fade on Android).
class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.brand,
      onPrimary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      error: AppColors.danger,
      outline: AppColors.line,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppText.family,
      textTheme: AppText.textTheme,
      scaffoldBackgroundColor: AppColors.pageBg,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.pageBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.nav,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
            fontFamily: AppText.family,
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.text),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.brandSoft,
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
              fontFamily: AppText.family,
              fontSize: 11.5,
              fontWeight: s.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w600,
              color: s.contains(WidgetState.selected)
                  ? AppColors.brand
                  : AppColors.faint,
            )),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              size: 24,
              color: s.contains(WidgetState.selected)
                  ? AppColors.brand
                  : AppColors.faint,
            )),
      ),
      dividerTheme:
          const DividerThemeData(color: AppColors.line, space: 1, thickness: 1),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: SlideFadePageTransitionsBuilder(),
        TargetPlatform.fuchsia: SlideFadePageTransitionsBuilder(),
        TargetPlatform.linux: SlideFadePageTransitionsBuilder(),
        TargetPlatform.windows: SlideFadePageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.xl)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(AppRadii.xl))),
      ),
    );
  }
}

/// Push/pop transition for non-iOS platforms: the incoming page slides 24 px in while fading up; the page underneath
/// slides 12 px back and dims. iOS keeps the native Cupertino slide so swipe-back works.
class SlideFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const SlideFadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return FadeTransition(opacity: animation, child: child);
    final enter = CurvedAnimation(parent: animation, curve: const Cubic(0.2, 0, 0, 1));
    final leave = CurvedAnimation(parent: secondaryAnimation, curve: const Cubic(0.2, 0, 0, 1));
    return AnimatedBuilder(
      animation: Listenable.merge([enter, leave]),
      child: child,
      builder: (_, c) => Opacity(
        opacity: (enter.value * (1 - 0.6 * leave.value)).clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(24 * (1 - enter.value) - 12 * leave.value, 0), child: c),
      ),
    );
  }
}
