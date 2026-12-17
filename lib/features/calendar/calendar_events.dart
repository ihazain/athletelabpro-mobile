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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:wger/core/network/wger_base.dart';
import 'package:wger/database/powersync/powersync.dart';

/// The answer of a member to a date of a team event
enum CalendarAnswer {
  yes,
  no,
  maybe;

  static CalendarAnswer? parse(String? value) {
    for (final answer in values) {
      if (answer.name == value) {
        return answer;
      }
    }
    return null;
  }
}

/// One date of an event the user sees, as /api/v2/calendar/ returns it: a single event or
/// one date of a series, with the user's answer for team events
class CalendarDate {
  final int id;
  final DateTime date;
  final DateTime endDate;

  /// Wall-clock times in [timeZone] as HH:MM, null for an all-day event
  final String? startTime;
  final String? endTime;
  final String timeZone;
  final String title;
  final String kind;
  final String kindLabel;
  final String scope;
  final String? team;
  final String location;
  final String note;
  final bool repeats;
  final bool remind;
  final bool takesReplies;
  final bool mayReply;
  final CalendarAnswer? answer;
  final String reason;
  final String replyNote;

  const CalendarDate({
    required this.id,
    required this.date,
    required this.endDate,
    this.startTime,
    this.endTime,
    this.timeZone = '',
    required this.title,
    this.kind = 'other',
    this.kindLabel = '',
    this.scope = 'personal',
    this.team,
    this.location = '',
    this.note = '',
    this.repeats = false,
    this.remind = false,
    this.takesReplies = false,
    this.mayReply = false,
    this.answer,
    this.reason = '',
    this.replyNote = '',
  });

  bool get allDay => startTime == null;

  /// The key of the date: an event and the day it starts on
  String get key => '$id|${DateFormat('yyyy-MM-dd').format(date)}';

  factory CalendarDate.fromJson(Map<String, dynamic> json) {
    final team = json['team'];
    return CalendarDate(
      id: json['id'] as int,
      date: DateTime.parse(json['date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
      startTime: json['start_time'] as String?,
      endTime: json['end_time'] as String?,
      timeZone: json['time_zone'] as String? ?? '',
      title: json['title'] as String? ?? '',
      kind: json['kind'] as String? ?? 'other',
      kindLabel: json['kind_label'] as String? ?? '',
      scope: json['scope'] as String? ?? 'personal',
      team: team is Map ? team['name'] as String? : null,
      location: json['location'] as String? ?? '',
      note: json['note'] as String? ?? '',
      repeats: json['repeats'] as bool? ?? false,
      remind: json['remind'] as bool? ?? false,
      takesReplies: json['takes_replies'] as bool? ?? false,
      mayReply: json['may_reply'] as bool? ?? false,
      answer: CalendarAnswer.parse(json['answer'] as String?),
      reason: json['reason'] as String? ?? '',
      replyNote: json['reply_note'] as String? ?? '',
    );
  }

  CalendarDate withAnswer(CalendarAnswer answer, String reason, String note) => CalendarDate(
    id: id,
    date: date,
    endDate: endDate,
    startTime: startTime,
    endTime: endTime,
    timeZone: timeZone,
    title: title,
    kind: kind,
    kindLabel: kindLabel,
    scope: scope,
    team: team,
    location: location,
    note: this.note,
    repeats: repeats,
    remind: remind,
    takesReplies: takesReplies,
    mayReply: mayReply,
    answer: answer,
    reason: reason,
    replyNote: note,
  );
}

/// How many days the app shows ahead
const calendarDaysAhead = 28;

/// Riverpod retries a failed provider by itself; offline that is a request every few
/// seconds. The dates load again when Home is opened or an event changes.
Duration? _noRetry(int count, Object error) => null;

final _day = DateFormat('yyyy-MM-dd');

/// Loads the dates of the next [calendarDaysAhead] days from the server
typedef CalendarFetcher = Future<List<CalendarDate>> Function(DateTime start, DateTime end);

final calendarFetcherProvider = Provider<CalendarFetcher>((ref) {
  return (start, end) async {
    final base = ref.read(wgerBaseProvider);
    final data = await base.fetch(
      base.makeUrl('calendar', query: {'start': _day.format(start), 'end': _day.format(end)}),
    );
    if (data is! List) {
      return const [];
    }
    return [for (final row in data) CalendarDate.fromJson(row as Map<String, dynamic>)];
  };
});

/// Saves the user's answer to a date of a team event
typedef CalendarReplier =
    Future<void> Function(CalendarDate date, CalendarAnswer answer, String reason, String note);

final calendarReplierProvider = Provider<CalendarReplier>((ref) {
  return (date, answer, reason, note) async {
    final base = ref.read(wgerBaseProvider);
    await base.post({
      'event': date.id,
      'date': _day.format(date.date),
      'answer': answer.name,
      'reason': answer == CalendarAnswer.yes ? '' : reason,
      'note': note,
    }, base.makeUrl('calendar-reply'));
  };
});

/// Changes whenever PowerSync brings a new, changed or deleted event the user sees,
/// within a second of the coach saving it
final calendarSignalProvider = StreamProvider.autoDispose<String>((ref) async* {
  final db = await ref.watch(powerSyncInstanceProvider.future);
  yield* db
      .watch(
        'SELECT COUNT(*) AS n, MAX(updated) AS latest, GROUP_CONCAT(id) AS ids '
        'FROM teams_calendarevent',
      )
      .map((rows) {
        if (rows.isEmpty) {
          return '';
        }
        final row = rows.first;
        return '${row['n']}|${row['latest']}|${row['ids']}';
      });
});

/// The dates of today and the next [calendarDaysAhead] days, loaded again when the synced
/// events change. They come from the server, so without a connection the list is empty.
final upcomingCalendarProvider = FutureProvider.autoDispose<List<CalendarDate>>(
  retry: _noRetry,
  (ref) async {
    ref.watch(calendarSignalProvider.select((signal) => signal.value));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return ref.watch(calendarFetcherProvider)(
      today,
      today.add(const Duration(days: calendarDaysAhead)),
    );
  },
);

/// The dates of a range of days (at most 92, the server's limit), loaded again when
/// the synced events change. Empty without a connection.
final calendarRangeProvider = FutureProvider.autoDispose
    .family<List<CalendarDate>, (DateTime, DateTime)>(retry: _noRetry, (ref, range) async {
      ref.watch(calendarSignalProvider.select((signal) => signal.value));
      return ref.watch(calendarFetcherProvider)(range.$1, range.$2);
    });

/// Whether the date runs over [day], from its first to its last day
bool calendarDateCovers(CalendarDate date, DateTime day) {
  final first = DateTime(date.date.year, date.date.month, date.date.day);
  final last = DateTime(date.endDate.year, date.endDate.month, date.endDate.day);
  return !day.isBefore(first) && !day.isAfter(last);
}
