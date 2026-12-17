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
import 'package:wger/features/routines/widgets/routines_list.dart';

final now = DateTime(2026, 11, 20, 9);

Routine program(int id, String name, DateTime start, DateTime end) =>
    Routine(id: id, name: name, start: start, end: end);

void main() {
  final running = program(1, 'Kraft A', DateTime(2026, 11, 2), DateTime(2027, 1, 24));
  final endsToday = program(2, 'Short block', DateTime(2026, 11, 10), DateTime(2026, 11, 20));
  final soon = program(3, 'Winter', DateTime(2026, 12, 1), DateTime(2027, 2, 1));
  final later = program(4, 'Spring', DateTime(2027, 3, 1), DateTime(2027, 5, 1));
  final old = program(5, 'Summer', DateTime(2026, 6, 1), DateTime(2026, 8, 31));
  final older = program(6, 'Spring 2026', DateTime(2026, 3, 1), DateTime(2026, 5, 31));
  final planB = Routine(id: 7, name: 'b plan', isTemplate: true);
  final planA = Routine(id: 8, name: 'A plan', isTemplate: true);

  test('running programs first, then the coming, the plans and the finished ones', () {
    final sections = RoutineSections.of(
      [old, planB, later, running, soon, endsToday, older, planA],
      now,
    );

    // A program running until today still runs; the one ending first comes first
    expect(sections.running, [endsToday, running]);
    expect(sections.upcoming, [soon, later]);
    expect(sections.plans, [planA, planB]);
    expect(sections.past, [old, older]);
  });

  test('a program starting today runs, one that ended yesterday is finished', () {
    final startsToday = program(9, 'New', DateTime(2026, 11, 20), DateTime(2026, 12, 20));
    final endedYesterday = program(10, 'Done', DateTime(2026, 10, 1), DateTime(2026, 11, 19));
    final sections = RoutineSections.of([startsToday, endedYesterday], now);
    expect(sections.running, [startsToday]);
    expect(sections.past, [endedYesterday]);
  });

  test('the week of a running program counts from its start, within its weeks', () {
    // From Monday 2 Nov: the 20th is in the third week of twelve
    expect(programWeek(running, now), (3, 12));
    expect(programWeek(running, DateTime(2026, 11, 2)), (1, 12));
    expect(programWeek(running, DateTime(2027, 1, 24)), (12, 12));
  });
}
