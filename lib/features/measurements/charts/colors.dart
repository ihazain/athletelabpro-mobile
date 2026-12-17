/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2020 - 2026 wger Team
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
import 'package:wger/features/measurements/charts/series.dart';

/// Fill of a plan period band, shared with the legend so its swatch matches.
Color planBandColor(BuildContext context) =>
    VizColors.categorical.first.withValues(alpha: VizStroke.areaOpacity);

/// The component colours in order: what [componentColor] indexes into, and
/// what the spark painters take as a whole. One list, so a spark segment, its
/// full-chart line and the legend never drift apart.
List<Color> componentPalette(BuildContext context) => VizColors.categorical;

/// Colour of the [index]-th [MeasurementSeriesRole.component] line. Shared
/// with the legend so a component's colour matches its line.
Color componentColor(BuildContext context, int index) => vizCategorical(index);

/// Colours of the measured values, their average and their trend.
const rawSeriesColor = Color(0xFF0072B2);
const trendSeriesColor = Color(0xFFE69F00);
const averageSeriesColor = Color(0xFF009E73);

/// Colour of a change bar, by which way it points: the diverging pair around
/// zero. Whether up or down is good depends on the goal, the colour only tells
/// them apart.
Color deltaColor(BuildContext context, num delta) =>
    delta < 0 ? VizColors.negativeStrong : VizColors.positiveStrong;
