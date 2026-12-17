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

import 'package:drift/drift.dart' as drift;
import 'package:wger/database/powersync/database.dart';

/// What was eaten, roughly: which meal, a few words and how big it was
class MealNote {
  static const meals = ['breakfast', 'lunch', 'dinner', 'snack'];
  static const sizes = ['small', 'normal', 'large'];
  static const textMax = 300;

  /// Upper bound of one meal's estimate in kcal, as on the server
  static const caloriesMax = 5000;

  final String? id;

  /// Calendar day, as UTC midnight like every synced date column
  final DateTime date;
  final String meal;
  final String text;
  final String size;

  /// The athlete's own estimate in kcal, null when not given
  final int? calories;

  /// Whether the athlete's coaches may see the meal
  final bool shared;

  const MealNote({
    this.id,
    required this.date,
    required this.meal,
    this.text = '',
    this.size = 'normal',
    this.calories,
    this.shared = false,
  });

  /// From the local table
  const MealNote.fromDb({
    required String id,
    required DateTime date,
    required String meal,
    required String description,
    String? size,
    int? calories,
    bool? shared,
  }) : this(
         id: id,
         date: date,
         meal: meal,
         text: description,
         size: size ?? 'normal',
         calories: calories,
         shared: shared ?? false,
       );

  JournalMealTableCompanion toCompanion() => JournalMealTableCompanion(
    id: id == null ? const drift.Value.absent() : drift.Value(id!),
    date: drift.Value(DateTime.utc(date.year, date.month, date.day)),
    meal: drift.Value(meal),
    description: drift.Value(text),
    size: drift.Value(size),
    calories: drift.Value(calories),
    shared: drift.Value(shared),
  );
}
