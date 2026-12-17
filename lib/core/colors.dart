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

import 'package:material_ui/material_ui.dart';
import 'package:wger/core/visualization_tokens.dart';

const COLOR_SURPLUS = VizColors.low;

/// [nrOfItems] chart colors (at least one) in the categorical order of the
/// visualization tokens, repeating after the eighth.
///
/// [scheme] is kept for the callers; the order is the same in both themes.
List<Color> chartColorPalette(int nrOfItems, ColorScheme scheme) {
  final count = nrOfItems < 1 ? 1 : nrOfItems;
  return List.generate(count, vizCategorical);
}

/// Black or white, whichever contrasts more with [background].
///
/// For labels drawn directly on a data color, which has no matching `on` role
/// the way a scheme surface does.
Color onChartColor(Color background) {
  final luminance = background.computeLuminance();
  final contrastWithBlack = (luminance + 0.05) / 0.05;
  final contrastWithWhite = 1.05 / (luminance + 0.05);

  return contrastWithBlack >= contrastWithWhite ? Colors.black : Colors.white;
}

/// The palette from [chartColorPalette], repeating once exhausted so a caller
/// pulling more colors than it asked for can never run out.
Iterable<Color> generateChartColors(int nrOfItems, ColorScheme scheme) sync* {
  final colors = chartColorPalette(nrOfItems, scheme);

  while (true) {
    yield* colors;
  }
}
