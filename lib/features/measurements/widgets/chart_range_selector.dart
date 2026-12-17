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
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/features/measurements/charts/range.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// A pill switch to pick the [ChartRange] the charts below cover.
class ChartRangeSelector extends StatelessWidget {
  final ChartRange value;
  final ValueChanged<ChartRange> onChanged;

  const ChartRangeSelector({required this.value, required this.onChanged, super.key});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);

    // Centred like the period switch of the journal review, the full name for screen
    // readers and as tooltip
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Center(
        child: PillSegments<ChartRange>(
          key: const ValueKey('chart-range'),
          values: ChartRange.values,
          selected: value,
          onChanged: onChanged,
          minSegmentWidth: 48,
          segment: (range) => PillSegment(
            range.shortLabel(i18n),
            tooltip: range.label(i18n),
            key: ValueKey('chart-range-${range.name}'),
          ),
        ),
      ),
    );
  }
}
