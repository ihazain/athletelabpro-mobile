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

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wger/features/calendar/calendar_events.dart';

void main() {
  test('a date is read from the API row', () {
    final date = CalendarDate.fromJson({
      'id': 7,
      'date': '2026-12-01',
      'end_date': '2026-12-01',
      'start_time': '18:00',
      'end_time': '20:00',
      'all_day': false,
      'time_zone': 'Europe/Berlin',
      'title': 'Home game',
      'kind': 'game',
      'kind_label': 'Game or competition',
      'scope': 'team',
      'team': {'id': 3, 'name': 'Lions'},
      'location': 'Arena',
      'note': '',
      'repeats': true,
      'remind': true,
      'takes_replies': true,
      'may_reply': true,
      'answer': 'maybe',
      'reason': 'school',
      'reply_note': 'Late',
    });

    expect(
      (date.id, date.key, date.startTime, date.team, date.answer, date.reason, date.allDay),
      (7, '7|2026-12-01', '18:00', 'Lions', CalendarAnswer.maybe, 'school', false),
    );
  });

  test('an all-day date without a team and an unknown answer', () {
    final date = CalendarDate.fromJson({
      'id': 1,
      'date': '2026-12-01',
      'end_date': '2026-12-03',
      'start_time': null,
      'end_time': null,
      'title': 'Camp',
      'team': null,
      'answer': '',
    });

    expect((date.allDay, date.team, date.answer), (true, null, null));
  });

  test('the dates load again when the synced events change', () async {
    final signal = StreamController<String>();
    var fetched = 0;
    final container = ProviderContainer.test(
      overrides: [
        calendarSignalProvider.overrideWith((ref) => signal.stream),
        calendarFetcherProvider.overrideWithValue((start, end) async {
          fetched++;
          expect(end.difference(start).inDays, calendarDaysAhead);
          return [CalendarDate(id: fetched, date: start, endDate: start, title: 'Event $fetched')];
        }),
      ],
    );
    final subscription = container.listen(upcomingCalendarProvider, (_, _) {});
    await container.read(upcomingCalendarProvider.future);
    expect(fetched, 1);

    signal.add('1|2026-11-28T10:00|7');
    await Future<void>.delayed(Duration.zero);
    final dates = await container.read(upcomingCalendarProvider.future);
    expect((fetched, dates.single.title), (2, 'Event 2'));

    subscription.close();
    await signal.close();
  });
}
