/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2026 - 2026 wger Team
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

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:wger/core/consts.dart';
import 'package:wger/features/routines/models/exercise_progress.dart';
import 'package:wger/features/routines/models/log.dart';
import 'package:wger/features/routines/models/session.dart';

Log set(int exercise, num? weight, num? reps, {int unit = WEIGHT_UNIT_KG, int repUnit = 1}) => Log(
  exerciseId: exercise,
  routineId: 1,
  weight: weight,
  weightUnitId: unit,
  repetitions: reps,
  repetitionsUnitId: repUnit,
  date: DateTime.utc(2026),
);

/// A session at noon UTC of [day], the same calendar day in Berlin
WorkoutSession on(DateTime day, List<Log> logs) => WorkoutSession(
  routineId: 1,
  datetimeStart: DateTime.utc(day.year, day.month, day.day, 12),
  logs: logs,
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  const zone = 'Europe/Berlin';
  // A Wednesday
  final today = DateTime(2026, 11, 18, 15);

  test('the estimated one-rep max of a set by Epley, in kg', () {
    expect(estimatedOneRepMax(set(1, 100, 5)), closeTo(116.67, 0.01));
    expect(estimatedOneRepMax(set(1, 100, 1)), 100);
    expect(estimatedOneRepMax(set(1, 100, 1, unit: WEIGHT_UNIT_LB)), closeTo(45.36, 0.01));
    expect(estimatedOneRepMax(set(1, null, 5)), isNull);
    expect(estimatedOneRepMax(set(1, 100, null)), isNull);
    expect(estimatedOneRepMax(set(1, 0, 5)), isNull);
    expect(estimatedOneRepMax(set(1, 100, 0)), isNull);
    // Seconds instead of repetitions
    expect(estimatedOneRepMax(set(1, 100, 30, repUnit: 2)), isNull);
  });

  test('each exercise with its best estimate per day, the most recently trained first', () {
    final progress = exerciseProgress(
      [
        on(DateTime(2026, 11, 2), [set(1, 100, 5), set(1, 105, 3), set(2, 60, 8)]),
        on(DateTime(2026, 11, 16), [set(1, 110, 5), set(1, 100, 8)]),
        on(DateTime(2026, 11, 18), [set(2, 65, 8)]),
      ],
      zone,
      today,
    );

    expect([for (final p in progress) p.exerciseId], [2, 1]);
    final bench = progress[1];
    expect(
      [for (final (day, _) in bench.days) day],
      [
        DateTime(2026, 11, 2),
        DateTime(2026, 11, 16),
      ],
    );
    // 100 × 5 beats 105 × 3, 110 × 5 beats 100 × 8
    expect(bench.days.first.$2, closeTo(116.67, 0.01));
    expect(bench.days.last.$2, closeTo(128.33, 0.01));
    expect(bench.best.weight, 110);
    expect(bench.change, closeTo(0.1, 0.001));
    expect(progress[0].change, closeTo(65 / 60 - 1, 0.001));
  });

  test('the weeks run from the day six days back to today, the day before is left out', () {
    final progress = exerciseProgress(
      [
        on(DateTime(2026, 11, 11), [set(1, 200, 1)]),
        on(DateTime(2026, 11, 12), [set(1, 100, 1)]),
        on(DateTime(2026, 11, 18), [set(1, 110, 1)]),
        on(DateTime(2026, 11, 19), [set(1, 300, 1)]),
      ],
      zone,
      today,
      weeks: 1,
    );

    expect(
      [for (final (day, value) in progress.single.days) (day.day, value)],
      [
        (12, 100),
        (18, 110),
      ],
    );
  });

  test('an exercise trained on one day has no change', () {
    final progress = exerciseProgress(
      [
        on(DateTime(2026, 11, 18), [set(1, 100, 5)]),
      ],
      zone,
      today,
    );

    expect(progress.single.change, isNull);
  });

  test('sessions and sets of the last weeks against as many weeks before', () {
    final summary = TrainingSummary.of(
      [
        // Before both spans
        on(DateTime(2026, 11, 4), [set(1, 100, 5)]),
        // The span before: Nov 5 to 11
        on(DateTime(2026, 11, 5), [set(1, 100, 5), set(1, 100, 5)]),
        on(DateTime(2026, 11, 11), [set(1, 100, 5)]),
        // The last week: Nov 12 to 18
        on(DateTime(2026, 11, 12), [set(1, 100, 5)]),
        on(DateTime(2026, 11, 18), [set(1, 100, 5), set(1, 100, 5), set(1, 100, 5)]),
        // Tomorrow
        on(DateTime(2026, 11, 19), [set(1, 100, 5)]),
      ],
      zone,
      today,
      weeks: 1,
    );

    expect(
      (summary.sessions, summary.sets, summary.sessionsBefore, summary.setsBefore),
      (2, 4, 2, 3),
    );
  });

  test('weeks in a row count back from this week, an untrained open week does not break them', () {
    // Wednesday 18 Nov: sessions in the two weeks before, none yet this week
    final sessions = [on(DateTime(2026, 11, 10), []), on(DateTime(2026, 11, 4), [])];
    expect(weekStreak(sessions, zone, today), 2);
    expect(weekStreak([...sessions, on(DateTime(2026, 11, 16), [])], zone, today), 3);
    // A gap ends the streak
    expect(weekStreak([on(DateTime(2026, 11, 4), [])], zone, today), 0);
  });

  test('this week counts training days from Monday to Sunday, two sessions a day once', () {
    final sessions = [
      on(DateTime(2026, 11, 16), []),
      on(DateTime(2026, 11, 16), []),
      on(DateTime(2026, 11, 22), []),
      on(DateTime(2026, 11, 15), []),
    ];
    expect(trainedThisWeek(sessions, zone, today), 2);
  });

  test('a new best is a last day above all before it and above the first', () {
    final days = [DateTime(2026, 11, 1), DateTime(2026, 11, 8), DateTime(2026, 11, 15)];
    ExerciseProgress p(List<double> values) => ExerciseProgress(1, [
      for (var i = 0; i < values.length; i++) (days[i], values[i]),
    ], set(1, 1, 1));
    expect(
      newBests([
        p([100, 110, 120]),
        p([100, 130, 120]),
        p([100]),
        p([100, 100]),
      ]),
      1,
    );
  });

  test('sessions and sets per week, Monday first, oldest week first, empty weeks as zero', () {
    final weeks = weeklyTraining(
      [
        on(DateTime(2026, 11, 16), [set(1, 100, 5), set(1, 100, 5)]),
        on(DateTime(2026, 11, 22), [set(1, 100, 5)]),
        on(DateTime(2026, 11, 2), [set(1, 100, 5)]),
        on(DateTime(2026, 10, 1), [set(1, 100, 5)]),
      ],
      zone,
      today,
      weeks: 3,
    );
    expect(weeks.map((w) => w.$1), [
      DateTime(2026, 11, 2),
      DateTime(2026, 11, 9),
      DateTime(2026, 11, 16),
    ]);
    expect(weeks.map((w) => (w.$2, w.$3)), [(1, 1), (0, 0), (2, 3)]);
  });
}
