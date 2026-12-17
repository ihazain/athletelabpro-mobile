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
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/calendar/calendar_reminders.dart';
import 'package:wger/features/calendar/widgets/upcoming_events.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

class _FakeScheduler extends CalendarReminderScheduler {
  var calls = 0;

  @override
  Future<void> schedule(
    List<CalendarReminder> reminders,
    CalendarReminderLabels labels,
    Future<void> Function() initialize,
  ) async {
    calls++;
  }
}

void main() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  CalendarDate game({CalendarAnswer? answer, int id = 1, int inDays = 1}) => CalendarDate(
    id: id,
    date: today.add(Duration(days: inDays)),
    endDate: today.add(Duration(days: inDays)),
    startTime: '18:00',
    endTime: '20:00',
    title: 'Home game $id',
    kind: 'game',
    kindLabel: 'Game or competition',
    scope: 'team',
    team: 'Lions',
    location: 'Arena',
    takesReplies: true,
    mayReply: true,
    answer: answer,
  );

  Widget render(List<CalendarDate> dates, {CalendarReplier? replier, _FakeScheduler? scheduler}) =>
      ProviderScope(
        overrides: [
          upcomingCalendarProvider.overrideWith((ref) async => dates),
          calendarReminderSchedulerProvider.overrideWithValue(scheduler ?? _FakeScheduler()),
          if (replier != null) calendarReplierProvider.overrideWithValue(replier),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CalendarReminders(
              child: Column(
                children: [
                  for (final date in dates) CalendarEventRow(date: date, day: 'Tomorrow'),
                ],
              ),
            ),
          ),
        ),
      );

  testWidgets('a date with its time, details and the own answer', (tester) async {
    await tester.pumpWidget(render([game(answer: CalendarAnswer.yes)]));
    await tester.pumpAndSettle();

    expect(find.text('Tomorrow · 18:00–20:00'), findsOneWidget);
    expect(find.text('Home game 1'), findsOneWidget);
    expect(find.text('Game or competition · Arena · Lions'), findsOneWidget);
    expect(find.text('Coming'), findsOneWidget);
  });

  testWidgets('the coming dates put their reminders on the phone once loaded', (tester) async {
    final scheduler = _FakeScheduler();
    await tester.pumpWidget(render([game(), game(id: 2, inDays: 9)], scheduler: scheduler));
    await tester.pumpAndSettle();

    expect(scheduler.calls, 1);
  });

  test('the event marks of a day in the colours of their kind', () {
    final dates = [game(), game(id: 2, inDays: 9)];
    final tomorrow = today.add(const Duration(days: 1));

    expect(calendarEventMarks(dates, tomorrow), [calendarKindColors['game']]);
    expect(calendarEventMarks(dates, today), isEmpty);
  });

  testWidgets('answering a date with a reason', (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(
      render(
        [game()],
        replier: (date, answer, reason, note) async =>
            saved.add('${date.key} ${answer.name} $reason $note'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Answer'), findsOneWidget);

    await tester.tap(find.text('Home game 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not coming'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('calendar-reason')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Injured').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('calendar-reply-note')), 'Knee');
    await tester.tap(find.byKey(const ValueKey('calendar-reply-save')));
    await tester.pumpAndSettle();

    final day = game().key;
    expect(saved, ['$day no injured Knee']);
  });
}
