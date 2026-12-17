/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2020, 2025 wger Team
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

import 'package:collection/collection.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/colors.dart';
import 'package:wger/features/routines/models/log.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

class MuscleGroup {
  final String name;
  final double percentage;
  final Color color;

  MuscleGroup(this.name, this.percentage, this.color);
}

class MuscleGroupsCard extends StatelessWidget {
  final List<Log> logs;

  /// A smaller donut with the legend beside it, e.g. next to the session form
  final bool compact;

  const MuscleGroupsCard(this.logs, {this.compact = false, super.key});

  List<MuscleGroup> _getMuscleGroups(BuildContext context) {
    final allMuscles = logs
        .expand((log) => [...log.exerciseObj.muscles, ...log.exerciseObj.musclesSecondary])
        .toList();
    if (allMuscles.isEmpty) {
      return [];
    }
    final muscleCounts = allMuscles.groupListsBy((muscle) => muscle.nameTranslated(context));
    final total = allMuscles.length;
    final colors = chartColorPalette(muscleCounts.length, Theme.of(context).colorScheme);

    return muscleCounts.entries.mapIndexed((index, entry) {
      final percentage = (entry.value.length / total) * 100;

      return MuscleGroup(entry.key, percentage, colors[index]);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final muscles = _getMuscleGroups(context);
    final theme = Theme.of(context);
    final i18n = AppLocalizations.of(context);

    if (compact) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 112,
                child: PieChart(
                  PieChartData(
                    sections: [
                      for (final muscle in muscles)
                        PieChartSectionData(
                          color: muscle.color,
                          value: muscle.percentage,
                          title: muscle.percentage >= 12
                              ? i18n.percentValue(muscle.percentage.toStringAsFixed(0))
                              : '',
                          radius: 26,
                          titleStyle: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: onChartColor(muscle.color),
                          ),
                        ),
                    ],
                    sectionsSpace: 2,
                    centerSpaceRadius: 26,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i18n.muscles, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    for (final muscle in muscles.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1.5),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: muscle.color,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                muscle.name,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              i18n.muscles,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sections: muscles.map((muscle) {
                    return PieChartSectionData(
                      color: muscle.color,
                      value: muscle.percentage,
                      title: i18n.percentValue(muscle.percentage.toStringAsFixed(0)),
                      radius: 50,
                      titleStyle: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: onChartColor(muscle.color),
                      ),
                    );
                  }).toList(),
                  sectionsSpace: 2,
                  centerSpaceRadius: 40,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: muscles.map((muscle) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      color: muscle.color,
                    ),
                    const SizedBox(width: 8),
                    Text(muscle.name),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
