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

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:wger/core/widgets/dashboard/heatmap.dart';
import 'package:wger/features/routines/models/log.dart';
import 'package:wger/features/routines/models/session.dart';

WorkoutSession session(DateTime start, int sets) => WorkoutSession(
  routineId: 1,
  datetimeStart: start,
  logs: [
    for (var i = 0; i < sets; i++)
      Log(exerciseId: 1, routineId: 1, iteration: 1, slotEntryId: 1, date: start),
  ],
);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  // A Wednesday
  final today = DateTime(2026, 11, 18, 15);

  Map<DateTime, HeatCell> cells(List<List<HeatCell>> weeks) => {
    for (final day in weeks.expand((week) => week)) day.date: day,
  };

  test('the grid ends with the current week and starts on a Monday', () {
    final weeks = heatmapWeeks(today, 4, [], 'Africa/Abidjan');

    expect(weeks, hasLength(4));
    expect(weeks.every((week) => week.length == 7), isTrue);
    expect(weeks.first.first.date, DateTime(2026, 10, 26));
    expect(weeks.last.last.date, DateTime(2026, 11, 22));
  });

  test('days are shaded by sets relative to the busiest day', () {
    final weeks = heatmapWeeks(today, 4, [
      session(DateTime.utc(2026, 11, 2, 10), 8),
      session(DateTime.utc(2026, 11, 3, 10), 4),
      session(DateTime.utc(2026, 11, 4, 10), 2),
      // A session without logged sets
      session(DateTime.utc(2026, 11, 5, 10), 0),
      // Two sessions on one day add up
      session(DateTime.utc(2026, 11, 6, 8), 3),
      session(DateTime.utc(2026, 11, 6, 18), 3),
    ], 'Africa/Abidjan');
    final byDate = cells(weeks);

    expect(byDate[DateTime(2026, 11, 2)]!.level, 4);
    expect(byDate[DateTime(2026, 11, 3)]!.level, 2);
    expect(byDate[DateTime(2026, 11, 4)]!.level, 1);
    expect(byDate[DateTime(2026, 11, 5)]!.level, 1);
    expect(byDate[DateTime(2026, 11, 6)]!.sessions, 2);
    expect(byDate[DateTime(2026, 11, 6)]!.level, 3);
    expect(byDate[DateTime(2026, 11, 7)]!.level, 0);
  });

  test('the first day and today count, days before the grid and after today do not', () {
    final weeks = heatmapWeeks(today, 4, [
      session(DateTime.utc(2026, 10, 25, 10), 50),
      session(DateTime.utc(2026, 10, 26, 10), 2),
      session(DateTime.utc(2026, 11, 18, 10), 2),
      session(DateTime.utc(2026, 11, 19, 10), 50),
    ], 'Africa/Abidjan');
    final byDate = cells(weeks);

    expect(byDate[DateTime(2026, 10, 26)]!.level, 4);
    expect(byDate[DateTime(2026, 11, 18)]!.level, 4);
    expect(byDate[DateTime(2026, 11, 19)]!.isFuture, isTrue);
    expect(byDate[DateTime(2026, 11, 19)]!.level, 0);
    expect(byDate[DateTime(2026, 11, 19)]!.sessions, 0);
  });

  test('a session counts for its day in the owner zone, also across the DST switch', () {
    final weeks = heatmapWeeks(DateTime(2026, 10, 28), 2, [
      // 22:30 UTC on 24 October is 00:30 on the 25th in Berlin (summer time)
      session(DateTime.utc(2026, 10, 24, 22, 30), 1),
      // 22:30 UTC on 25 October is 23:30 on the 25th (winter time)
      session(DateTime.utc(2026, 10, 25, 22, 30), 1),
    ], 'Europe/Berlin');
    final byDate = cells(weeks);

    expect(byDate[DateTime(2026, 10, 24)]!.sessions, 0);
    expect(byDate[DateTime(2026, 10, 25)]!.sessions, 2);
    expect(byDate.keys.toSet(), hasLength(14));
  });
}
