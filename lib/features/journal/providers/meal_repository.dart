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

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wger/database/powersync/database.dart';
import 'package:wger/features/journal/models/meal_note.dart';

final mealRepositoryProvider = Provider<MealRepository>(
  (ref) => MealRepository(ref.read(driftPowerSyncDatabase)),
);

/// The rough meals of one calendar day (UTC midnight), in the order they were written
final mealsOfDayProvider = StreamProvider.family<List<MealNote>, DateTime>(
  (ref, day) => ref.watch(mealRepositoryProvider).watchDay(day),
);

/// The rough meals of the 7 days up to and including the given day (UTC midnight)
final mealsOfWeekProvider = StreamProvider.family<List<MealNote>, DateTime>(
  (ref, day) => ref
      .watch(mealRepositoryProvider)
      .watchRange(DateTime.utc(day.year, day.month, day.day - 6), day),
);

/// Reads and writes the rough meals in the local PowerSync table; the sync brings them to
/// the server, also when they were written offline.
class MealRepository {
  final DriftPowersyncDatabase _db;

  MealRepository(this._db);

  Stream<List<MealNote>> watchDay(DateTime day) {
    final date = DateTime.utc(day.year, day.month, day.day);
    return (_db.select(_db.journalMealTable)
          ..where((t) => t.date.equalsValue(date))
          ..orderBy([(t) => OrderingTerm(expression: t.id)]))
        .watch();
  }

  /// The meals from [first] to [last], both calendar days included
  Stream<List<MealNote>> watchRange(DateTime first, DateTime last) {
    final days = [
      for (
        var day = DateTime.utc(first.year, first.month, first.day);
        !day.isAfter(last);
        day = DateTime.utc(day.year, day.month, day.day + 1)
      )
        day,
    ];
    return (_db.select(_db.journalMealTable)
          ..where((t) => t.date.isInValues(days))
          ..orderBy([(t) => OrderingTerm(expression: t.id)]))
        .watch();
  }

  Future<void> add(MealNote meal) async {
    await _db.into(_db.journalMealTable).insert(meal.toCompanion());
  }

  Future<void> delete(String id) async {
    await (_db.delete(_db.journalMealTable)..where((t) => t.id.equals(id))).go();
  }
}
