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
import 'package:wger/features/routines/models/routine.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/widgets/routines_list.dart';

void main() {
  // A Thursday
  final now = DateTime(2026, 11, 19, 18);
  final routine = Routine(
    id: 7,
    created: DateTime(2026, 11, 1),
    name: 'Base block',
    start: DateTime(2026, 11, 2),
    end: DateTime(2026, 11, 29),
  );

  WorkoutSession session(int routineId, DateTime day) => WorkoutSession(
    routineId: routineId,
    datetimeStart: day,
    impression: WorkoutImpression.values[1],
    logs: const [],
  );

  test('counts the sessions of the program this week, in total and the last one', () {
    final stats = ProgramStats.of(routine, [
      session(7, DateTime(2026, 11, 16, 9)),
      session(7, DateTime(2026, 11, 17, 9)),
      session(7, DateTime(2026, 11, 12, 9)),
      session(8, DateTime(2026, 11, 18, 9)),
      // Planned for later, not counted yet
      session(7, DateTime(2026, 11, 20, 9)),
    ], now);

    expect(stats.sessionsThisWeek, 2);
    expect(stats.sessionsTotal, 3);
    expect(stats.daysSinceLast, 2);
    expect(stats.setsLastWeek, 0);
  });

  test('without a session there is no last training', () {
    final stats = ProgramStats.of(routine, const [], now);
    expect((stats.sessionsTotal, stats.daysSinceLast), (0, null));
  });
}
