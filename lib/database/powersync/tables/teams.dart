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

/// The notes the coaches addressed to the athlete, read only (see [PowersyncCoachNoteTable])
@DataClassName('CoachNoteRow')
class CoachNoteTable extends Table {
  @override
  String get tableName => 'teams_teamnote';

  TextColumn get id => text()();
  IntColumn get teamId => integer().named('team_id').nullable()();
  IntColumn get athleteId => integer().named('athlete_id').nullable()();

  /// Named so it doesn't hide drift's text() builder
  TextColumn get noteText => text().named('text').withDefault(const Constant(''))();
  TextColumn get created => text().nullable()();
}

/// The notes the coaches addressed to the athlete, read only. The app shows them from the
/// coach-notes endpoint (with author and team) and watches this table to load them again
/// as soon as one arrives, changes or goes.
const PowersyncCoachNoteTable = ps.Table(
  'teams_teamnote',
  [
    ps.Column.integer('team_id'),
    ps.Column.integer('athlete_id'),
    ps.Column.text('text'),
    ps.Column.text('created'),
  ],
);

/// The calendar events the user sees, read only (see [PowersyncCalendarEventTable])
@DataClassName('CalendarEventRow')
class CalendarEventTable extends Table {
  @override
  String get tableName => 'teams_calendarevent';

  TextColumn get id => text()();
  IntColumn get teamId => integer().named('team_id').nullable()();
  TextColumn get updated => text().nullable()();
}

/// The calendar events the user sees, read only and only as a signal: the app loads the
/// dates (series expanded, with the own answer) from /api/v2/calendar/ and watches this
/// table to load them again when an event is added, changed or deleted.
const PowersyncCalendarEventTable = ps.Table(
  'teams_calendarevent',
  [
    ps.Column.integer('team_id'),
    ps.Column.text('updated'),
  ],
);
