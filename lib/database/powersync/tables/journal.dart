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
import 'package:powersync/powersync.dart' as ps;
import 'package:wger/database/converters/date_only_text_converter.dart';
import 'package:wger/features/journal/models/journal_entry.dart';
import 'package:wger/features/journal/models/meal_note.dart';

/// The athlete's journal, one row per day (rarely two, when two devices wrote offline).
@UseRowClass(JournalEntry, constructor: 'fromDb')
class JournalEntryTable extends Table {
  @override
  String get tableName => 'journal_entry';

  TextColumn get id => text().clientDefault(() => ps.uuid.v7())();
  TextColumn get date => text().map(const DateOnlyTextConverter())();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get mood => integer().nullable()();
  IntColumn get energy => integer().nullable()();
  IntColumn get sleep => integer().nullable()();
  IntColumn get soreness => integer().nullable()();
  IntColumn get stress => integer().nullable()();
  RealColumn get sleepHours => real().named('sleep_hours').nullable()();
  IntColumn get eveningMood => integer().named('evening_mood').nullable()();
  IntColumn get eveningEnergy => integer().named('evening_energy').nullable()();
  IntColumn get strain => integer().nullable()();

  /// Nullable: rows synced before the column existed read as NULL until they sync again
  BoolColumn get shared => boolean().withDefault(const Constant(false)).nullable()();
}

const PowersyncJournalEntryTable = ps.Table(
  'journal_entry',
  [
    ps.Column.text('date'),
    ps.Column.text('note'),
    ps.Column.integer('mood'),
    ps.Column.integer('energy'),
    ps.Column.integer('sleep'),
    ps.Column.integer('soreness'),
    ps.Column.integer('stress'),
    ps.Column.real('sleep_hours'),
    ps.Column.integer('evening_mood'),
    ps.Column.integer('evening_energy'),
    ps.Column.integer('strain'),
    ps.Column.integer('shared'),
  ],
);

/// What the athlete ate, roughly: several rows per day
@UseRowClass(MealNote, constructor: 'fromDb')
class JournalMealTable extends Table {
  @override
  String get tableName => 'journal_meal';

  TextColumn get id => text().clientDefault(() => ps.uuid.v7())();
  TextColumn get date => text().map(const DateOnlyTextConverter())();
  TextColumn get meal => text()();

  /// Named so it doesn't hide drift's text() builder
  TextColumn get description => text().named('text').withDefault(const Constant(''))();
  TextColumn get size => text().nullable()();
  IntColumn get calories => integer().nullable()();
  BoolColumn get shared => boolean().withDefault(const Constant(false)).nullable()();
}

const PowersyncJournalMealTable = ps.Table(
  'journal_meal',
  [
    ps.Column.text('date'),
    ps.Column.text('meal'),
    ps.Column.text('text'),
    ps.Column.text('size'),
    ps.Column.integer('calories'),
    ps.Column.integer('shared'),
  ],
);
