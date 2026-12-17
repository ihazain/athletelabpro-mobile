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

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/routines/notifications/workout_notification_content.dart';
import 'package:wger/features/routines/notifications/workout_notification_service.dart';

final _logger = Logger('CalendarReminders');

/// The hour of the evening before, in the event's zone, as the server's e-mails
const calendarRemindHour = 18;

/// Notification ids of the reminders start here, apart from the workout notification
const calendarReminderIdBase = 7000000;

const _payloadPrefix = 'calendar|';
const _channelId = 'calendar_reminders';

/// A reminder the phone shows the evening before a date
class CalendarReminder {
  final CalendarDate date;
  final DateTime at;

  const CalendarReminder(this.date, this.at);
}

tz.Location _zone(String name) {
  try {
    return name.isEmpty ? tz.UTC : tz.getLocation(name);
  } on tz.LocationNotFoundException {
    return tz.UTC;
  }
}

/// The reminders of the dates that ask for one and the user did not decline, at
/// [calendarRemindHour] on the evening before in the event's zone, only those still to come
List<CalendarReminder> calendarReminders(List<CalendarDate> dates, DateTime now) {
  final reminders = <CalendarReminder>[];
  for (final date in dates) {
    if (!date.remind || date.answer == CalendarAnswer.no) {
      continue;
    }
    final before = date.date.subtract(const Duration(days: 1));
    final at = tz.TZDateTime(
      _zone(date.timeZone),
      before.year,
      before.month,
      before.day,
      calendarRemindHour,
    );
    if (at.isAfter(now)) {
      reminders.add(CalendarReminder(date, at));
    }
  }
  return reminders;
}

/// The texts of the reminders, from the app's translations
class CalendarReminderLabels {
  final String channel;
  final String Function(String time) tomorrowAt;
  final String tomorrowAllDay;

  const CalendarReminderLabels({
    required this.channel,
    required this.tomorrowAt,
    required this.tomorrowAllDay,
  });
}

/// Puts the reminders on the phone: the ones scheduled before are cancelled and the
/// current ones scheduled again, so changed and declined dates drop out.
class CalendarReminderScheduler {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<void> schedule(
    List<CalendarReminder> reminders,
    CalendarReminderLabels labels,
    Future<void> Function() initialize,
  ) async {
    try {
      // The plugin is set up once with the actions of the workout notifications
      await initialize();
      for (final pending in await _plugin.pendingNotificationRequests()) {
        if (pending.payload?.startsWith(_payloadPrefix) ?? false) {
          await _plugin.cancel(id: pending.id);
        }
      }
      var index = 0;
      for (final reminder in reminders.take(50)) {
        final date = reminder.date;
        await _plugin.zonedSchedule(
          id: calendarReminderIdBase + index++,
          scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
          title: date.title,
          body: [
            if (date.allDay) labels.tomorrowAllDay else labels.tomorrowAt(date.startTime!),
            if (date.location.isNotEmpty) date.location,
          ].join(' · '),
          payload: '$_payloadPrefix${date.key}',
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              labels.channel,
              importance: Importance.defaultImportance,
              category: AndroidNotificationCategory.event,
            ),
            iOS: const DarwinNotificationDetails(),
          ),
        );
      }
    } catch (error, stack) {
      // Without the permission or on a platform without notifications nothing is shown
      _logger.warning('Calendar reminders could not be scheduled', error, stack);
    }
  }
}

final calendarReminderSchedulerProvider = Provider<CalendarReminderScheduler>(
  (ref) => CalendarReminderScheduler(),
);

/// Schedules the reminders of the dates, after the dates were loaded again
Future<void> scheduleCalendarReminders({
  required CalendarReminderScheduler scheduler,
  required WorkoutNotificationService service,
  required List<CalendarDate> dates,
  required CalendarReminderLabels labels,
  required WorkoutNotificationLabels workoutLabels,
}) => scheduler.schedule(
  calendarReminders(dates, DateTime.now()),
  labels,
  () => service.initialize(workoutLabels),
);
