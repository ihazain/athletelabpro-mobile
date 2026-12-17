/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c)  2026 wger Team
 *
 * wger Workout Manager is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Affero General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Affero General Public License for more details.
 *
 * You should have received a copy of the GNU Affero General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

// Colors of Athlete Lab Pro, the same as on zrlab.pro and the web pages: one brand
// blue as the only accent on white or dark zinc surfaces.
// * https://pub.dev/packages/flex_color_scheme

const Color wgerPrimaryColor = Color(0xff3c83f6);
const Color wgerPrimaryButtonColor = Color(0xff2563eb);
const Color wgerPrimaryColorLight = Color(0xff60a5fa);
const Color wgerSecondaryColor = Color(0xff2563eb);
const Color wgerSecondaryColorLight = Color(0xff93c5fd);
const Color wgerTertiaryColor = Color(0xff60a5fa);

/// Page background in the dark theme: zinc grey, not black
const Color brandDarkBackground = Color(0xff18181b);

/// Text color of the light theme and page background of the splash screen
const Color brandInk = Color(0xff09090b);

const FlexSubThemesData wgerSubThemeData = FlexSubThemesData(
  fabSchemeColor: SchemeColor.primary,
  inputDecoratorBorderType: FlexInputBorderType.outline,
  inputDecoratorIsFilled: false,
  inputDecoratorRadius: 12,
  useMaterial3Typography: true,
  appBarScrolledUnderElevation: 0,
  navigationBarIndicatorOpacity: 0.18,
  navigationBarIndicatorSchemeColor: SchemeColor.primary,
  navigationBarHeight: 60,
  cardRadius: 18,
  cardElevation: 0,
  filledButtonRadius: 999,
  elevatedButtonRadius: 999,
  outlinedButtonRadius: 999,
  textButtonRadius: 999,
  chipRadius: 999,
  switchThumbFixedSize: true,
  dialogRadius: 22,
  bottomSheetRadius: 22,
);

const String wgerDisplayFont = 'Inter';
const String brandFont = 'Inter';

FlexTones _tones(Brightness brightness, {bool highContrast = false}) =>
    (highContrast ? FlexTones.ultraContrast(brightness) : FlexTones.vivid(brightness))
        .monochromeSurfaces();

/// Zinc instead of the darkest grey tone of the palette for the dark page background
ColorScheme _withBrandSurface(ColorScheme scheme) =>
    scheme.brightness == Brightness.dark ? scheme.copyWith(surface: brandDarkBackground) : scheme;

// Make a light ColorScheme from the seeds.
final ColorScheme schemeLight = SeedColorScheme.fromSeeds(
  primary: wgerPrimaryColor,
  primaryKey: wgerPrimaryColor,
  secondaryKey: wgerSecondaryColor,
  secondary: wgerSecondaryColor,
  tertiaryKey: wgerTertiaryColor,
  brightness: Brightness.light,
  tones: _tones(Brightness.light),
);

// Make a dark ColorScheme from the seeds.
final ColorScheme schemeDark = _withBrandSurface(
  SeedColorScheme.fromSeeds(
    primary: wgerPrimaryColorLight,
    primaryKey: wgerPrimaryColor,
    secondaryKey: wgerSecondaryColor,
    tertiaryKey: wgerTertiaryColor,
    brightness: Brightness.dark,
    tones: _tones(Brightness.dark),
  ),
);

// Make a high contrast light ColorScheme from the seeds
final ColorScheme schemeLightHc = SeedColorScheme.fromSeeds(
  primaryKey: wgerPrimaryColor,
  secondaryKey: wgerSecondaryColor,
  brightness: Brightness.light,
  tones: _tones(Brightness.light, highContrast: true),
);

// Make a ultra contrast dark ColorScheme from the seeds.
final ColorScheme schemeDarkHc = SeedColorScheme.fromSeeds(
  primaryKey: wgerPrimaryColor,
  secondaryKey: wgerSecondaryColor,
  brightness: Brightness.dark,
  tones: _tones(Brightness.dark, highContrast: true),
);

const wgerTextTheme = TextTheme(
  displayLarge: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.2,
  ),
  displayMedium: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w800,
    letterSpacing: -1,
  ),
  displaySmall: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
  ),
  headlineLarge: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
  ),
  headlineMedium: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  ),
  headlineSmall: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  ),
  titleLarge: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  ),
  titleMedium: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w600,
  ),
  titleSmall: TextStyle(
    fontFamily: wgerDisplayFont,
    fontWeight: FontWeight.w600,
  ),
);

/// The size of the page titles in every app bar
const pageTitleSize = 24.0;

/// Brand details on top of a generated theme: Inter everywhere, flat app bars on the
/// page color and cards with a hairline border like the glass panels on the web.
ThemeData _brand(ThemeData theme) {
  final scheme = theme.colorScheme;
  final isDark = scheme.brightness == Brightness.dark;
  final border = isDark ? const Color(0x24ffffff) : const Color(0xffe4e4e7);

  return theme.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: theme.appBarTheme.copyWith(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      // The one size of all page titles, also of the bars with a tappable title
      titleTextStyle: theme.textTheme.titleLarge?.copyWith(
        fontSize: pageTitleSize,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: theme.cardTheme.copyWith(
      color: isDark ? const Color(0xff1f1f23) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
    ),
    navigationBarTheme: theme.navigationBarTheme.copyWith(
      backgroundColor: scheme.surface.withValues(alpha: 0.92),
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: theme.dividerTheme.copyWith(color: border),
    // iOS-like switch: a full track without outline, always a white thumb
    switchTheme: theme.switchTheme.copyWith(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? (isDark ? const Color(0xff6b6b6b) : const Color(0xfff5f5f5))
            : Colors.white,
      ),
      trackColor: WidgetStateProperty.resolveWith((states) {
        final checked = states.contains(WidgetState.selected);
        // The web app's switch blue, in both modes
        final color = checked
            ? wgerPrimaryButtonColor
            : (isDark ? const Color(0xff505055) : const Color(0xffe2e2e4));
        return states.contains(WidgetState.disabled) ? color.withValues(alpha: 0.5) : color;
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}

ThemeData _build(ColorScheme scheme) {
  final isDark = scheme.brightness == Brightness.dark;
  return _brand(
    (isDark ? FlexThemeData.dark : FlexThemeData.light)(
      colorScheme: scheme,
      useMaterial3: true,
      subThemesData: wgerSubThemeData,
      textTheme: wgerTextTheme,
      fontFamily: brandFont,
    ),
  );
}

final wgerLightTheme = _build(schemeLight);

final wgerDarkTheme = _build(schemeDark);

final wgerLightThemeHc = _build(schemeLightHc);

final wgerDarkThemeHc = _build(schemeDarkHc);

/// Builds a theme for [brightness] with the palette generated from [seed],
/// e.g. the platform's dynamic color. Sub-themes and typography match the fixed
/// themes, so only the hues change.
///
/// With [highContrast] the palette is spread over a wider tonal range, matching
/// the fixed high contrast themes the OS accessibility setting switches to.
ThemeData wgerThemeFromSeed(
  Color seed,
  Brightness brightness, {
  bool highContrast = false,
}) {
  return _build(
    SeedColorScheme.fromSeeds(
      primaryKey: seed,
      brightness: brightness,
      tones: highContrast ? FlexTones.ultraContrast(brightness) : FlexTones.vivid(brightness),
    ),
  );
}

CalendarStyle getWgerCalendarStyle(ThemeData theme) {
  final scheme = theme.colorScheme;
  final selectedDecoration = BoxDecoration(
    color: scheme.primary,
    shape: BoxShape.circle,
  );
  // table_calendar defaults these to a near-white that only works on a dark
  // circle, and primary is light in dark mode.
  final selectedTextStyle = TextStyle(color: scheme.onPrimary, fontSize: 16);

  return CalendarStyle(
    outsideDaysVisible: false,
    todayDecoration: BoxDecoration(
      color: scheme.primary.withValues(alpha: 0.18),
      shape: BoxShape.circle,
    ),
    todayTextStyle: TextStyle(color: scheme.primary, fontSize: 16, fontWeight: FontWeight.w700),
    markerDecoration: BoxDecoration(
      color: scheme.primary,
      shape: BoxShape.circle,
    ),
    selectedDecoration: selectedDecoration,
    selectedTextStyle: selectedTextStyle,
    rangeStartDecoration: selectedDecoration,
    rangeStartTextStyle: selectedTextStyle,
    rangeEndDecoration: selectedDecoration,
    rangeEndTextStyle: selectedTextStyle,
    rangeHighlightColor: scheme.primaryContainer,
  );
}
