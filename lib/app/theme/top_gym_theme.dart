import 'package:flutter/material.dart';

import 'top_gym_motion.dart';

abstract final class TopGymTypography {
  static const fontFamily = 'Cairo';
  static const fontFallback = <String>['Segoe UI', 'Arial'];

  static const headerUser = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );
  static const sidebarBrand = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    fontSize: 14,
    fontWeight: FontWeight.w800,
    height: 1.2,
    letterSpacing: .2,
  );
  static const sidebarClub = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );
  static const sidebarSection = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const sidebarItem = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    height: 1.25,
  );
  static const syncStatus = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );
  static const headerControl = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
}

abstract final class TopGymShellMetrics {
  static const appBarHeight = 56.0;
  static const headerActionSize = 36.0;
  static const headerIconSize = 18.0;
  static const sidebarIconSize = 20.0;
  static const sidebarCollapsedWidth = 72.0;
  static const sidebarExpandedWidth = 252.0;
  static const headerHorizontalPadding = 18.0;
  static const headerCompactHorizontalPadding = 8.0;
  static const sidebarExpandedHorizontalPadding = 14.0;
  static const sidebarCollapsedHorizontalPadding = 8.0;
  static const sidebarCollapsedHeaderHorizontalPadding = 0.0;
  static const sidebarCollapsedLogoSize = 24.0;
  static const sidebarLogoSize = 24.0;
  static const sidebarItemHeight = 44.0;
  static const sidebarSectionHeight = 42.0;
  static const sidebarContentInset = 8.0;
  static const sidebarIconLeading = 18.0;
  static const sidebarLabelLeading = 56.0;
  static const sidebarLogoGap = 10.0;
  static const sidebarSectionTopPadding = 17.0;
  static const sidebarSectionBottomPadding = 7.0;
  static const sidebarSectionHorizontalPadding = 18.0;
  static const sidebarItemGap = 11.0;
  static const sidebarItemBottomGap = 4.0;
  static const sidebarItemHorizontalPadding = 12.0;

  static double appBarHeightForTextScale(double textScale) {
    final scaledBrandContent =
        12 +
        (TopGymTypography.sidebarBrand.fontSize! *
                    TopGymTypography.sidebarBrand.height! +
                TopGymTypography.sidebarClub.fontSize! *
                    TopGymTypography.sidebarClub.height!) *
            textScale;
    return scaledBrandContent > appBarHeight
        ? scaledBrandContent
        : appBarHeight;
  }
}

abstract final class TopGymColors {
  static const brand = Color(0xFFE59500);
  static const brandHover = Color(0xFFCC8400);
  static const brandPressed = Color(0xFFB37400);
  static const onBrand = Color(0xFF111318);
  static const sidebarNavy = Color(0xFF10203E);
  static const darkCanvas = Color(0xFF111318);
  static const darkSurface = Color(0xFF1A1E25);
  static const darkElevated = Color(0xFF20242B);
  static const darkBorder = Color(0xFF2D333E);
  static const darkText = Color(0xFFF6F7F9);
  static const darkSecondary = Color(0xFFB4BCC9);
  static const lightCanvas = Color(0xFFF6F5F2);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightElevated = Color(0xFFFAF9F6);
  static const lightBorder = Color(0xFFE4E1DA);
  static const lightText = Color(0xFF14171F);
  static const lightSecondary = Color(0xFF4B5262);
}

abstract final class TopGymSemanticColors {
  static const success = Color(0xFF15803D);
  static const warning = Color(0xFFB77900);
  static const error = Color(0xFFB4232F);
  static const information = Color(0xFF285FA5);
  static const chartBlue = Color(0xFF5E8FCA);
  static const lightPageIdentity = Color(0xFF4338CA);

  static Color subscriptionStatus(String status, {required bool dark}) =>
      switch (status) {
        'active' => dark ? const Color(0xFF80D6A0) : const Color(0xFF236B3B),
        'expiring' => dark ? const Color(0xFFFFD27A) : const Color(0xFF805500),
        'expired' => dark ? const Color(0xFFFF9A9A) : const Color(0xFF9E2F32),
        'frozen' => dark ? const Color(0xFF92C5FF) : const Color(0xFF245D9C),
        'archived' => dark ? const Color(0xFFBDC4CE) : const Color(0xFF59616D),
        _ => dark ? const Color(0xFFC4C9D1) : const Color(0xFF5B626D),
      };
}

abstract final class TopGymPresetColors {
  static const topGymOrange = Color(0xFFE59500);
  static const premiumPurple = Color(0xFF6D5BD0);
  static const modernBlue = Color(0xFF2563EB);
  static const emeraldGreen = Color(0xFF059669);
}

abstract final class TopGymSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const base = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class TopGymControlSizes {
  static const formField = 48.0;
}

abstract final class TopGymRadius {
  static const small = 6.0;
  static const medium = 10.0;
  static const large = 14.0;
  static const modal = 18.0;
}

ThemeData buildTopGymTheme(
  Brightness brightness, {
  Color primaryColor = TopGymColors.brand,
  Color secondaryColor = TopGymSemanticColors.lightPageIdentity,
  bool compactDensity = false,
}) {
  final dark = brightness == Brightness.dark;
  final surface = dark ? TopGymColors.darkSurface : TopGymColors.lightSurface;
  final canvas = dark ? TopGymColors.darkCanvas : TopGymColors.lightCanvas;
  final text = dark ? TopGymColors.darkText : TopGymColors.lightText;
  final secondary = dark
      ? TopGymColors.darkSecondary
      : TopGymColors.lightSecondary;
  final border = dark ? TopGymColors.darkBorder : TopGymColors.lightBorder;
  const clickableCursor = WidgetStateMouseCursor.clickable;
  final onPrimary = _contrastColor(primaryColor);
  final onSecondary = _contrastColor(secondaryColor);
  final scheme = ColorScheme.fromSeed(
    seedColor: primaryColor,
    brightness: brightness,
    primary: primaryColor,
    onPrimary: onPrimary,
    secondary: secondaryColor,
    onSecondary: onSecondary,
    surface: surface,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    dividerColor: border,
    fontFamily: TopGymTypography.fontFamily,
    fontFamilyFallback: TopGymTypography.fontFallback,
    textTheme: ThemeData(brightness: brightness).textTheme.apply(
      fontFamily: TopGymTypography.fontFamily,
      fontFamilyFallback: TopGymTypography.fontFallback,
      bodyColor: text,
      displayColor: text,
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        side: BorderSide(color: border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.modal),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: compactDensity,
      contentPadding: EdgeInsets.symmetric(
        horizontal: compactDensity ? 12 : 14,
        vertical: compactDensity ? 11 : 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        borderSide: BorderSide(color: primaryColor, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        borderSide: BorderSide(color: scheme.error, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            minimumSize: const Size(44, 42),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            foregroundColor: onPrimary,
            backgroundColor: primaryColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TopGymRadius.medium),
            ),
          ).copyWith(
            mouseCursor: clickableCursor,
            animationDuration: TopGymMotion.micro,
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            minimumSize: const Size(44, 42),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            side: BorderSide(color: border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TopGymRadius.medium),
            ),
          ).copyWith(
            mouseCursor: clickableCursor,
            animationDuration: TopGymMotion.micro,
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style:
          TextButton.styleFrom(
            minimumSize: const Size(44, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TopGymRadius.medium),
            ),
          ).copyWith(
            mouseCursor: clickableCursor,
            animationDuration: TopGymMotion.micro,
          ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(40, 40)).copyWith(
        mouseCursor: clickableCursor,
        animationDuration: TopGymMotion.micro,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        side: BorderSide(color: border),
      ),
    ),
    listTileTheme: const ListTileThemeData(mouseCursor: clickableCursor),
    switchTheme: const SwitchThemeData(mouseCursor: clickableCursor),
    checkboxTheme: const CheckboxThemeData(mouseCursor: clickableCursor),
    radioTheme: const RadioThemeData(mouseCursor: clickableCursor),
    popupMenuTheme: const PopupMenuThemeData(mouseCursor: clickableCursor),
    tabBarTheme: const TabBarThemeData(mouseCursor: clickableCursor),
    dataTableTheme: DataTableThemeData(
      headingRowColor: WidgetStatePropertyAll(
        dark ? const Color(0xFF303640) : const Color(0xFFE8E3DA),
      ),
      headingTextStyle: TextStyle(
        color: text,
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w800,
        fontSize: 14,
      ),
      headingRowHeight: 52,
      dividerThickness: .7,
      headingCellCursor: clickableCursor,
      dataRowCursor: clickableCursor,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? TopGymColors.darkElevated : surface,
      contentTextStyle: TextStyle(
        color: text,
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        side: BorderSide(color: border),
      ),
      insetPadding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
      elevation: 2,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: surface,
      selectedIconTheme: IconThemeData(color: primaryColor),
      selectedLabelTextStyle: TextStyle(
        color: primaryColor,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: TextStyle(color: secondary),
    ),
    visualDensity: compactDensity
        ? VisualDensity.compact
        : VisualDensity.standard,
  );
}

Color _contrastColor(Color background) {
  final luminance = background.computeLuminance();
  final whiteContrast = 1.05 / (luminance + .05);
  final blackContrast = (luminance + .05) / .05;
  return whiteContrast >= blackContrast ? Colors.white : Colors.black;
}
