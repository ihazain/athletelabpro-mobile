/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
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

import 'package:material_ui/material_ui.dart';

/// Colors and strokes of every chart, stat and status display, from docs/design.md (part 2) in
/// the server repository. The web app carries the same values; the rest of the UI keeps
/// the theme colors.
abstract final class VizColors {
  /// Series and categories, assigned in this order; more than 8 should be grouped
  static const categorical = [
    Color(0xFF0072B2), // Blue
    Color(0xFFE69F00), // Amber
    Color(0xFF009E73), // Green
    Color(0xFFCC79A7), // Magenta
    Color(0xFFD55E00), // Orange
    Color(0xFF56B4E9), // Sky
    Color(0xFF882255), // Wine
    Color(0xFF332288), // Indigo
  ];

  /// Ordered values from low to high (volume, intensity, heatmaps)
  static const sequential = [
    Color(0xFFEAF4FC),
    Color(0xFFB9DDF3),
    Color(0xFF6CB6E8),
    Color(0xFF2685C6),
    Color(0xFF005A9C),
  ];

  /// Deviation around a meaningful midpoint (target, baseline, zero)
  static const negativeStrong = Color(0xFFB2182B);
  static const negativeMild = Color(0xFFEF8A62);
  static const neutral = Color(0xFFF7F7F7);
  static const positiveMild = Color(0xFF67A9CF);
  static const positiveStrong = Color(0xFF2166AC);

  /// Readiness and threshold states, always shown with a label or icon
  static const ready = Color(0xFF16A34A);
  static const takeCare = Color(0xFFF59E0B);
  static const low = Color(0xFFDC3C40);

  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFD97706);
  static const error = Color(0xFFDC2626);
  static const info = Color(0xFF2563EB);
}

abstract final class VizStroke {
  static const primary = 2.5;
  static const comparison = 2.0;
  static const context = 1.5;
  static const grid = 1.0;
  static const focus = 3.5;
  static const dashed = 2.0;

  /// Dash pattern of planned, target and forecast lines
  static const dash = [6, 4];

  /// Opacity of the fill below a line or of a band
  static const areaOpacity = 0.15;
}

/// The [index]-th categorical color, repeating after the 8th
Color vizCategorical(int index) => VizColors.categorical[index % VizColors.categorical.length];

/// The sequential color of a [share] between 0 (lowest) and 1 (highest)
Color vizSequential(double share) {
  final steps = VizColors.sequential.length - 1;
  return VizColors.sequential[(share.clamp(0.0, 1.0) * steps).round()];
}
