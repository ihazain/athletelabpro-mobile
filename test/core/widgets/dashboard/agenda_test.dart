/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2020 - 2026 wger Team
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
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/features/account/models/user_profile.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/routines/models/day.dart';
import 'package:wger/features/routines/models/day_data.dart';
import 'package:wger/features/routines/models/routine.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/routines_notifier.dart';
import 'package:wger/features/routines/providers/workout_session_repository.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

import '../../../../test_data/routines.dart';

class _StubUserProfileNotifier extends UserProfileNotifier {
  @override
  Stream<UserProfile?> build() => Stream.value(UserProfile(id: 1, weightUnitStr: 'kg'));
}

class _StubRoutinesRiverpod extends RoutinesRiverpod {
  _StubRoutinesRiverpod(this._routine);

  final Routine _routine;

  @override
  Stream<RoutinesState> build() => Stream.value(RoutinesState(routines: [_routine]));
}

class _NoSessions implements WorkoutSessionRepository {
  @override
  Stream<List<WorkoutSession>> watchAllDrift() => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Offline extends NetworkStatus {
  @override
  bool build() => false;
}

DayData entry(DateTime date, Day? day, {int iteration = 1}) =>
    DayData(iteration: iteration, date: date, label: '', day: day, slots: []);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  final upper = Day(id: 1, routineId: 1, name: 'Upper');
  final lower = Day(id: 2, routineId: 1, name: 'Lower');
  final rest = Day(id: 3, routineId: 1, name: 'Rest', isRest: true);

  test('mondayOf goes back to the Monday of the week', () {
    expect(mondayOf(DateTime(2026, 11, 18, 23, 30)), DateTime(2026, 11, 16));
    expect(mondayOf(DateTime(2026, 11, 16)), DateTime(2026, 11, 16));
    expect(mondayOf(DateTime(2026, 11, 22)), DateTime(2026, 11, 16));
    // Across a month boundary
    expect(mondayOf(DateTime(2026, 11, 1)), DateTime(2026, 10, 26));
  });

  test('agendaWeeks shows the week, or every week touching the month', () {
    final week = agendaWeeks(DateTime(2026, 11, 18), month: false);
    expect(week, hasLength(1));
    expect(week.first.first, DateTime(2026, 11, 16));
    expect(week.first.last, DateTime(2026, 11, 22));

    final month = agendaWeeks(DateTime(2026, 11, 18), month: true);
    expect(month.first.first, DateTime(2026, 10, 26));
    expect(month.last.last, DateTime(2026, 12, 6));
    expect(month.every((days) => days.length == 7), isTrue);
  });

  test('agendaWeeks keeps one entry per calendar day across a DST switch', () {
    // Clocks change on 29 March and 25 October 2026 in Europe
    for (final anchor in [DateTime(2026, 3, 29), DateTime(2026, 10, 25)]) {
      final days = agendaWeeks(anchor, month: true).expand((week) => week).toList();
      expect(days.toSet(), hasLength(days.length));
      for (final (index, day) in days.indexed.skip(1)) {
        final previous = days[index - 1];
        expect(day, DateTime(previous.year, previous.month, previous.day + 1));
        expect(day.hour, 0);
      }
    }
  });

  test('plannedOn lists the training days of a date without rest days or repeats', () {
    final date = DateTime(2026, 11, 18);
    final dayData = [
      entry(DateTime(2026, 11, 17), upper),
      entry(date, upper),
      entry(date, upper, iteration: 2),
      entry(date, lower),
      entry(date, rest),
      entry(date, null),
      entry(DateTime(2026, 11, 19), lower),
    ];

    expect(plannedOn(date, dayData).map((e) => e.day!.id), [1, 2]);
    expect(plannedOn(DateTime(2026, 11, 20), dayData), isEmpty);
  });

  test('plannedOn puts the days with a start time first, by their time', () {
    final date = DateTime(2026, 12, 4);
    final evening = Day(id: 4, routineId: 1, name: 'Evening', startTime: '18:00:00');
    final morning = Day(id: 5, routineId: 1, name: 'Morning', startTime: '07:30:00');
    final dayData = [
      entry(date, upper),
      entry(date, evening),
      entry(date, lower),
      entry(date, morning),
    ];
    expect(plannedOn(date, dayData).map((e) => e.day!.name), [
      'Morning',
      'Evening',
      'Upper',
      'Lower',
    ]);
  });

  test('trainedDays counts a session for its day in the owner zone', () {
    final sessions = [
      // 23:30 UTC is already the next day in Berlin
      WorkoutSession(routineId: 1, datetimeStart: DateTime.utc(2026, 11, 17, 23, 30)),
      WorkoutSession(routineId: 1, datetimeStart: DateTime.utc(2026, 11, 20, 10)),
    ];

    expect(trainedDays(sessions, 'Europe/Berlin'), {
      DateTime(2026, 11, 18),
      DateTime(2026, 11, 20),
    });
    expect(trainedDays(sessions, 'Africa/Abidjan'), {
      DateTime(2026, 11, 17),
      DateTime(2026, 11, 20),
    });
  });

  group('DashboardAgendaWidget', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = mondayOf(today);
    // A day of the same week other than today
    final other = today == monday ? DateTime(monday.year, monday.month, monday.day + 1) : monday;

    Widget render(List<CalendarDate> dates, {List<Widget> pinned = const []}) {
      final routine = getTestRoutine()
        ..dayData = [entry(today, upper)]
        ..isHydrated = true;
      return ProviderScope(
        overrides: [
          userProfileProvider.overrideWith(_StubUserProfileNotifier.new),
          routinesRiverpodProvider.overrideWith(() => _StubRoutinesRiverpod(routine)),
          workoutSessionRepositoryProvider.overrideWithValue(_NoSessions()),
          networkStatusProvider.overrideWith(_Offline.new),
          calendarRangeProvider.overrideWith((ref, range) async => dates),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: DashboardAgendaWidget(
              pinned: pinned,
              below: [
                for (var i = 0; i < 30; i++)
                  SizedBox(height: 80, child: Text('Below $i', key: ValueKey('below-$i'))),
              ],
            ),
          ),
        ),
      );
    }

    void size(WidgetTester tester, double height) {
      tester.view.physicalSize = Size(400, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    const status = Text('Status', key: ValueKey('pinned-status'));

    testWidgets('the week, the day and the pinned parts stay while the rest scrolls', (
      tester,
    ) async {
      size(tester, 900);
      await tester.pumpWidget(render(const [], pinned: [status]));
      await tester.pumpAndSettle();

      final todayButton = find.byType(AgendaDays);
      final pinned = find.byKey(const ValueKey('pinned-status'));
      final before = (tester.getTopLeft(todayButton), tester.getTopLeft(pinned));
      expect(find.text('Upper'), findsOneWidget);
      expect(tester.getTopLeft(pinned).dy, greaterThan(tester.getTopLeft(find.text('Upper')).dy));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('below-0'))).dy,
        greaterThan(tester.getTopLeft(pinned).dy),
      );

      await tester.drag(find.byKey(const ValueKey('dashboard-list')), const Offset(0, -600));
      await tester.pumpAndSettle();

      expect((tester.getTopLeft(todayButton), tester.getTopLeft(pinned)), before);
      expect(find.text('Upper'), findsOneWidget);
      expect(find.byKey(const ValueKey('below-0')), findsNothing);
    });

    testWidgets('on a low screen only the week stays', (tester) async {
      size(tester, 500);
      await tester.pumpWidget(render(const [], pinned: [status]));
      await tester.pumpAndSettle();

      final todayButton = find.byType(AgendaDays);
      final before = tester.getTopLeft(todayButton);
      expect(find.text('Upper'), findsOneWidget);
      expect(find.byKey(const ValueKey('pinned-status')), findsOneWidget);

      await tester.drag(find.byKey(const ValueKey('dashboard-list')), const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(todayButton), before);
      expect(find.text('Upper'), findsNothing);
      expect(find.byKey(const ValueKey('pinned-status')), findsNothing);
    });

    testWidgets('a day with many events scrolls in its own part over the pinned ones', (
      tester,
    ) async {
      size(tester, 900);
      final events = [
        for (var i = 0; i < 12; i++)
          CalendarDate(
            id: 100 + i,
            date: today,
            endDate: today,
            startTime: '${(8 + i).toString().padLeft(2, '0')}:00',
            title: 'Event $i',
            kind: 'meeting',
          ),
      ];
      await tester.pumpWidget(render(events, pinned: [status]));
      await tester.pumpAndSettle();

      final dayPart = tester.getSize(find.byKey(const ValueKey('dashboard-day')));
      final body = tester.getSize(find.byKey(const ValueKey('dashboard-agenda')));
      expect(dayPart.height, lessThanOrEqualTo(body.height * DashboardAgendaWidget.dayShare));
      expect(find.byKey(const ValueKey('pinned-status')), findsOneWidget);

      await tester.drag(find.byKey(const ValueKey('dashboard-day')), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Event 11').hitTestable(), findsOneWidget);
      expect(find.text('Event 0').hitTestable(), findsNothing);
    });

    testWidgets('the selected day lists its events under the trainings', (tester) async {
      final meeting = CalendarDate(
        id: 7,
        date: other,
        endDate: other,
        startTime: '17:00',
        title: 'Team meeting',
        kind: 'meeting',
      );
      await tester.pumpWidget(render([meeting]));
      await tester.pumpAndSettle();

      expect(find.text('Team meeting'), findsNothing);

      await tester.tap(find.byKey(ValueKey('agenda-day-${other.month}-${other.day}')));
      await tester.pumpAndSettle();

      expect(find.byKey(ValueKey('agenda-event-${meeting.key}')), findsOneWidget);
      expect(find.text('Team meeting'), findsOneWidget);
      expect(find.byKey(const ValueKey('agenda-nothing-planned')), findsNothing);
    });
  });
}
