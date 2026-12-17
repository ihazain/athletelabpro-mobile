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
import 'package:wger/core/consts.dart';
import 'package:wger/core/i18n.dart';
import 'package:wger/features/exercises/models/exercise.dart';
import 'package:wger/features/exercises/widgets/exercise_info_sheet.dart';
import 'package:wger/features/routines/models/repetition_unit.dart';
import 'package:wger/features/routines/models/set_config_data.dart';
import 'package:wger/features/routines/models/slot_data.dart';
import 'package:wger/features/routines/models/slot_entry.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// Colours of the blocks, the same as on the web pages (`.alp-block-N`)
const blockColors = [
  Color(0xFF22A06B),
  Color(0xFF1E90D6),
  Color(0xFFC445C4),
  Color(0xFFF08C2E),
  Color(0xFF7C5CD6),
  Color(0xFFE5484D),
  Color(0xFF0FA3A3),
  Color(0xFFB58A1B),
];

/// One exercise of the day with the letter of its block (A, or A1 and A2 in a superset)
class TimelineRow {
  final String label;
  final int block;
  final Exercise exercise;
  final List<String> lines;

  /// The set configurations of the exercise in this slot, for sets and repetitions
  final List<SetConfigData> configs;

  const TimelineRow({
    required this.label,
    required this.block,
    required this.exercise,
    required this.lines,
    this.configs = const [],
  });

  Color get color => blockColors[block % blockColors.length];

  /// Number of sets of all its configurations
  int get sets => configs.fold<num>(0, (n, c) => n + (c.nrOfSets ?? 1)).round();

  /// Repetitions as a single number or a range ("8-10"), null without any
  String? get reps {
    final low = configs.map((c) => c.repetitions).whereType<num>();
    if (low.isEmpty) {
      return null;
    }
    final high = configs.map((c) => c.maxRepetitions ?? c.repetitions).whereType<num>();
    String plain(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();
    final from = low.reduce((a, b) => a < b ? a : b);
    final to = high.reduce((a, b) => a > b ? a : b);
    return from == to ? plain(from) : '${plain(from)}-${plain(to)}';
  }

  /// The repetition unit when it isn't plain repetitions (seconds, until failure ...)
  RepetitionUnit? get otherRepetitionUnit {
    final unit = configs.map((c) => c.repetitionsUnit).whereType<RepetitionUnit>().firstOrNull;
    return unit == null || unit.id == REP_UNIT_REPETITIONS_ID ? null : unit;
  }
}

/// Sets, then the short text from the server: "3 × 5 × 80 kg". Older servers send no
/// short text, their full text is used instead.
String setLine(SetConfigData config) {
  final short = config.textReprShort;
  if (short == null || short.isEmpty) {
    return config.textReprWithType;
  }
  final sets = config.nrOfSets;
  final prefix = sets != null && sets > 1
      ? '${sets == sets.roundToDouble() ? sets.toInt() : sets} × '
      : '';
  return '$prefix$short${config.type.typeLabel}';
}

/// The exercises of the slots in order, one row per exercise and slot
List<TimelineRow> timelineRows(List<SlotData> slots) {
  final rows = <TimelineRow>[];
  for (final (index, slot) in slots.indexed) {
    final byExercise = <int, (Exercise, List<String>, List<SetConfigData>)>{};
    for (final config in slot.setConfigs) {
      final entry = byExercise.putIfAbsent(config.exercise.id, () => (config.exercise, [], []));
      entry.$3.add(config);
      final line = setLine(config);
      if (!entry.$2.contains(line)) {
        entry.$2.add(line);
      }
    }

    final letter = String.fromCharCode('A'.codeUnitAt(0) + index % 26);
    for (final (number, entry) in byExercise.values.indexed) {
      rows.add(
        TimelineRow(
          label: byExercise.length > 1 ? '$letter${number + 1}' : letter,
          block: index,
          exercise: entry.$1,
          lines: entry.$2,
          configs: entry.$3,
        ),
      );
    }
  }
  return rows;
}

/// The exercises of the day as a vertical timeline: the sets and repetitions on the left,
/// a ring in the colour of the block with its letter, the name on the right
class ExerciseTimeline extends StatelessWidget {
  final List<SlotData> slots;

  const ExerciseTimeline(this.slots, {super.key});

  static const double _ring = 38;

  /// Room for the sets and repetitions left of the rings
  static const double _setsWidth = 70;

  /// Weight and set type under the name, e.g. "80 kg", "Dropset"
  static List<String> _details(TimelineRow row, AppLocalizations i18n) {
    final details = <String>{};
    for (final config in row.configs) {
      final weight = config.weight;
      if (weight != null) {
        final plain = weight == weight.roundToDouble() ? weight.toInt().toString() : '$weight';
        details.add('$plain ${config.weightUnit?.name ?? ''}'.trim());
      }
      if (config.type != SlotEntryType.normal) {
        details.add(config.type.i18Label(i18n));
      }
    }
    return details.toList();
  }

  @override
  Widget build(BuildContext context) {
    final rows = timelineRows(slots);
    final theme = Theme.of(context);
    final i18n = AppLocalizations.of(context);
    final lineColor = theme.colorScheme.outlineVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          for (final (index, row) in rows.indexed)
            IntrinsicHeight(
              key: ValueKey('timeline-row-${row.label}'),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // "3 Sets" over "8-10 Reps" left of the ring, the name to its right
                  SizedBox(
                    width: _setsWidth,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 18),
                      child: Column(
                        key: ValueKey('timeline-sets-${row.label}'),
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            i18n.timelineSets(row.sets),
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (row.reps != null)
                            Text(
                              row.otherRepetitionUnit == null
                                  ? i18n.timelineReps(row.reps!)
                                  : '${row.reps} ${getServerStringTranslation(row.otherRepetitionUnit!.name, context)}',
                              textAlign: TextAlign.end,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: _ring + 6,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        // The line runs through the rings, not above the first or below the last
                        Positioned(
                          top: index == 0 ? _ring / 2 : 0,
                          bottom: index == rows.length - 1 ? null : 0,
                          height: index == rows.length - 1 ? _ring / 2 : null,
                          child: Container(width: 2, color: lineColor),
                        ),
                        _BlockRing(row: row, size: _ring),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 5, bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // A tap on the name shows how the exercise is done
                          ExerciseInfoName(
                            row.exercise,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -0.2,
                            ),
                          ),
                          for (final detail in _details(row, i18n))
                            Text(
                              detail,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BlockRing extends StatelessWidget {
  final TimelineRow row;
  final double size;

  const _BlockRing({required this.row, required this.size});

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final badge = row.label.length > 1 ? 22.0 : 18.0;

    return SizedBox(
      width: size + 6,
      height: size + 4,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            margin: const EdgeInsets.only(left: 3),
            decoration: BoxDecoration(
              color: surface,
              shape: BoxShape.circle,
              border: Border.all(color: row.color, width: 2.5),
            ),
            child: Icon(Icons.fitness_center, size: 20, color: row.color),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              height: 18,
              constraints: BoxConstraints(minWidth: badge),
              padding: const EdgeInsets.symmetric(horizontal: 3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: row.color,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: surface, width: 1.5),
              ),
              child: Text(
                row.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
