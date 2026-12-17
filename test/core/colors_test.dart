/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (C) wger Team
 *
 * wger Workout Manager is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Affero General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * wger Workout Manager is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Affero General Public License for more details.
 *
 * You should have received a copy of the GNU Affero General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/colors.dart';
import 'package:wger/theme/theme.dart';

void main() {
  final light = wgerLightTheme.colorScheme;
  final dark = wgerDarkTheme.colorScheme;

  group('chartColorPalette', () {
    test('returns as many colors as requested', () {
      for (final count in [1, 3, 5, 8, 15]) {
        expect(chartColorPalette(count, light), hasLength(count));
      }
    });

    test('falls back to a single color for zero or negative counts', () {
      expect(chartColorPalette(0, light), hasLength(1));
      expect(chartColorPalette(-5, light), hasLength(1));
    });

    test('follows the categorical order: blue, amber, green', () {
      expect(chartColorPalette(3, light), const [
        Color(0xFF0072B2),
        Color(0xFFE69F00),
        Color(0xFF009E73),
      ]);
    });

    test('is the same in both themes', () {
      expect(chartColorPalette(8, dark), chartColorPalette(8, light));
    });

    test('yields eight distinct colors, then repeats', () {
      final colors = chartColorPalette(9, light);
      expect(colors.take(8).toSet(), hasLength(8));
      expect(colors[8], colors[0]);
    });
  });

  group('onChartColor', () {
    double contrast(Color a, Color b) {
      final values = [a.computeLuminance(), b.computeLuminance()]..sort();

      return (values.last + 0.05) / (values.first + 0.05);
    }

    test('switches between white and black across the palette', () {
      expect(
        chartColorPalette(6, light).map(onChartColor).toSet(),
        containsAll(<Color>[Colors.white, Colors.black]),
      );
    });

    test('always picks the higher-contrast option', () {
      final colors = [
        ...chartColorPalette(8, light),
        ...chartColorPalette(8, dark),
        COLOR_SURPLUS,
        Colors.white,
        Colors.black,
      ];

      for (final color in colors) {
        final picked = onChartColor(color);
        final other = picked == Colors.black ? Colors.white : Colors.black;
        expect(
          contrast(color, picked),
          greaterThanOrEqualTo(contrast(color, other)),
          reason: 'wrong pick for $color',
        );
      }
    });

    test('clears 4.5:1 on the palette', () {
      for (final scheme in [light, dark]) {
        for (final color in chartColorPalette(8, scheme)) {
          expect(contrast(color, onChartColor(color)), greaterThan(4.5));
        }
      }
    });
  });

  group('generateChartColors', () {
    test('yields the palette in order', () {
      final palette = chartColorPalette(5, light);
      final iterator = generateChartColors(5, light).iterator;

      for (final expected in palette) {
        expect(iterator.moveNext(), isTrue);
        expect(iterator.current, equals(expected));
      }
    });

    test('repeats instead of running out or falling back to black', () {
      final palette = chartColorPalette(3, light);
      final iterator = generateChartColors(3, light).iterator;

      for (var i = 0; i < 12; i++) {
        expect(iterator.moveNext(), isTrue);
        expect(iterator.current, equals(palette[i % palette.length]));
        expect(iterator.current, isNot(equals(Colors.black)));
      }
    });

    test('keeps yielding for zero items', () {
      final iterator = generateChartColors(0, light).iterator;

      expect(iterator.moveNext(), isTrue);
      expect(iterator.moveNext(), isTrue);
    });
  });
}
