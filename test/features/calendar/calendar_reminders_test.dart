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
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/calendar/calendar_reminders.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);

  CalendarDate date(int id, DateTime day, {bool remind = true, CalendarAnswer? answer}) =>
      CalendarDate(
        id: id,
        date: day,
        endDate: day,
        startTime: '18:00',
        timeZone: 'Europe/Berlin',
        title: 'Event $id',
        remind: remind,
        answer: answer,
      );

  test('the evening before at 18:00 in the zone of the event', () {
    final now = DateTime.utc(2026, 11, 30, 12);

    final reminders = calendarReminders([date(1, DateTime(2026, 12, 2))], now);

    // 18:00 in Berlin is 17:00 UTC in winter
    expect(reminders.single.at.toUtc(), DateTime.utc(2026, 12, 1, 17));
  });

  test('no reminder without the switch, after a no or when the evening has passed', () {
    final now = DateTime.utc(2026, 12, 1, 18);

    final reminders = calendarReminders([
      date(1, DateTime(2026, 12, 3), remind: false),
      date(2, DateTime(2026, 12, 3), answer: CalendarAnswer.no),
      date(3, DateTime(2026, 12, 2)),
      date(4, DateTime(2026, 12, 3), answer: CalendarAnswer.maybe),
    ], now);

    expect([for (final reminder in reminders) reminder.date.id], [4]);
  });
}
