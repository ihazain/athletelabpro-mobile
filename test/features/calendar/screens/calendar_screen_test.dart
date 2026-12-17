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
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/features/account/models/user_profile.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/calendar/screens/calendar_screen.dart';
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

DayData entry(DateTime date, Day day) =>
    DayData(iteration: 1, date: date, label: '', day: day, slots: []);

void main() {
  setUpAll(tzdata.initializeTimeZones);

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(today.year, today.month, today.day + 1);

  CalendarDate event(
    int id,
    String title,
    DateTime day, {
    String? startTime,
    DateTime? endDay,
  }) => CalendarDate(
    id: id,
    date: day,
    endDate: endDay ?? day,
    startTime: startTime,
    title: title,
    kind: 'game',
  );

  final upper = Day(id: 1, routineId: 1, name: 'Upper', startTime: '07:30:00');
  final sprints = Day(id: 2, routineId: 1, name: 'Sprints');

  Widget render(List<CalendarDate> dates) {
    final routine = getTestRoutine()
      ..dayData = [entry(today, sprints), entry(today, upper)]
      ..isHydrated = true;
    return ProviderScope(
      overrides: [
        userProfileProvider.overrideWith(_StubUserProfileNotifier.new),
        routinesRiverpodProvider.overrideWith(() => _StubRoutinesRiverpod(routine)),
        workoutSessionRepositoryProvider.overrideWithValue(_NoSessions()),
        networkStatusProvider.overrideWith(_Offline.new),
        upcomingCalendarProvider.overrideWith((ref) async => dates),
        calendarRangeProvider.overrideWith((ref, range) async => dates),
      ],
      child: const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CalendarScreen(),
      ),
    );
  }

  test('a day lists the timed trainings first and the all-day events first', () {
    final content = CalendarDayContent.of(
      today,
      [entry(today, sprints), entry(today, upper)],
      [
        event(1, 'Evening game', today, startTime: '18:00'),
        event(2, 'Camp', today.subtract(const Duration(days: 1)), endDay: tomorrow),
        event(3, 'Next week', today.add(const Duration(days: 7))),
      ],
    );
    expect(content.trainings.map((e) => e.day!.name), ['Upper', 'Sprints']);
    expect(content.events.map((e) => e.title), ['Camp', 'Evening game']);
  });

  testWidgets('the agenda lists only the days with trainings or events', (tester) async {
    await tester.pumpWidget(render([event(1, 'Home game', tomorrow, startTime: '18:00')]));
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Upper'), findsOneWidget);
    expect(find.textContaining('07:30'), findsOneWidget);
    expect(find.text('Sprints'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('Home game'), findsOneWidget);
    final dayAfter = DateFormat.MMMEd('en').format(tomorrow.add(const Duration(days: 1)));
    expect(find.text(dayAfter), findsNothing);
  });

  testWidgets('the month shows the selected day under the grid', (tester) async {
    final other = DateTime(today.year, today.month, today.day == 15 ? 16 : 15);
    await tester.pumpWidget(render([event(1, 'Home game', today)]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-month')), findsOneWidget);
    expect(find.text('Upper'), findsOneWidget);
    expect(find.text('Home game'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('agenda-day-${other.month}-${other.day}')));
    await tester.pumpAndSettle();
    expect(find.text('Upper'), findsNothing);
    expect(find.text('Home game'), findsNothing);
    expect(find.text('Nothing planned for this day.'), findsOneWidget);
  });

  testWidgets('a swipe on the list changes between agenda and month', (tester) async {
    await tester.pumpWidget(render([event(1, 'Home game', today)]));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-month')), findsNothing);

    await tester.fling(find.byKey(const ValueKey('calendar-agenda')), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-month')), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-agenda')), findsNothing);
  });

  testWidgets('a tap on a day of the week starts the agenda there', (tester) async {
    final monday = mondayOf(today);
    final tuesday = DateTime(monday.year, monday.month, monday.day + 1);
    await tester.pumpWidget(render([event(1, 'Home game', monday)]));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('agenda-day-${tuesday.month}-${tuesday.day}')));
    await tester.pumpAndSettle();
    expect(find.text('Home game'), findsNothing);

    await tester.tap(find.byKey(ValueKey('agenda-day-${monday.month}-${monday.day}')));
    await tester.pumpAndSettle();
    expect(find.text('Home game'), findsOneWidget);
  });
}
