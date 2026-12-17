/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c)  2026 wger Team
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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:wger/core/form_screen.dart';
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/features/routines/models/routine.dart';
import 'package:wger/features/routines/providers/routines_repository.dart';
import 'package:wger/features/routines/screens/routine_list_screen.dart';
import 'package:wger/features/routines/screens/routine_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

import 'routine_list_screen_test.mocks.dart';

@GenerateMocks([RoutinesRepository])
void main() {
  late MockRoutinesRepository mockRoutinesRepository;

  final routine1 = Routine(
    id: 1,
    created: DateTime(2021, 01, 01),
    start: DateTime(2024, 11, 1),
    end: DateTime(2024, 12, 1),
    name: 'test 1',
    fitInWeek: false,
  );

  final routine2 = Routine(
    id: 2,
    created: DateTime(2021, 02, 12),
    start: DateTime(2024, 5, 5),
    end: DateTime(2024, 6, 6),
    name: 'test 2',
    fitInWeek: false,
  );

  setUp(() {
    mockRoutinesRepository = MockRoutinesRepository();
    when(mockRoutinesRepository.editDayServer(any)).thenAnswer((_) async => {});
    when(
      mockRoutinesRepository.watchAllDrift(),
    ).thenAnswer((_) => Stream.value([routine1, routine2]));
  });

  Widget renderWidget({locale = 'en', isOnline = true}) {
    final container = ProviderContainer.test(
      overrides: [
        networkStatusProvider.overrideWithValue(isOnline),
        routinesRepositoryProvider.overrideWithValue(mockRoutinesRepository),
      ],
    );

    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const RoutineListScreen(),
        routes: {
          FormScreen.routeName: (ctx) => const FormScreen(),
          RoutineScreen.routeName: (ctx) => const RoutineScreen(),
        },
      ),
    );
  }

  testWidgets('Test the widgets on the workout plans screen', (WidgetTester tester) async {
    await tester.pumpWidget(renderWidget());
    // Stream-based notifier: first emission is async, settle before asserting.
    await tester.pumpAndSettle();

    //debugDumpApp();
    expect(find.text('Routines'), findsOneWidget);
    expect(find.text('test 1'), findsOneWidget);
    expect(find.text('test 2'), findsOneWidget);
    expect(find.byType(Card), findsNWidgets(2));
    expect(find.byType(ListTile), findsNWidgets(2));
  });

  testWidgets('Test deleting an item using the Delete button', (WidgetTester tester) async {
    await tester.pumpWidget(renderWidget());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete).first);
    await tester.pumpAndSettle();

    // Confirmation dialog
    expect(find.byType(AlertDialog), findsOneWidget);
    verifyNever(mockRoutinesRepository.deleteLocalDrift(any));

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    // The delete goes through Drift + PowerSync, so it lands on the
    // repository rather than on a REST endpoint
    verify(mockRoutinesRepository.deleteLocalDrift(routine1.id)).called(1);
  });

  testWidgets('Cancelling the delete dialog deletes nothing', (WidgetTester tester) async {
    await tester.pumpWidget(renderWidget());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    verifyNever(mockRoutinesRepository.deleteLocalDrift(any));
  });

  testWidgets('Delete button stays enabled when offline', (WidgetTester tester) async {
    // Routine deletion syncs through PowerSync, so it must work offline.
    await tester.pumpWidget(renderWidget(isOnline: false));
    await tester.pumpAndSettle();

    final deleteButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.delete).first,
    );
    expect(deleteButton.onPressed, isNotNull);

    // The confirmation dialog opens and the delete reaches the repository
    await tester.tap(find.byIcon(Icons.delete).first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    verify(mockRoutinesRepository.deleteLocalDrift(routine1.id)).called(1);
  });

  testWidgets('The routine list has no button to create a routine', (WidgetTester tester) async {
    // Athletes follow their programs, coaches plan them on the web
    await tester.pumpWidget(renderWidget());
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('the program page has no menu with the exercise list', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(renderWidget());
    await tester.pumpAndSettle();

    expect(find.byWidgetPredicate((widget) => widget is PopupMenuButton), findsNothing);
    expect(find.text('Exercise list'), findsNothing);
  });

  testWidgets('the running program sits on top, then the coming, the plans, the finished', (
    WidgetTester tester,
  ) async {
    final today = DateTime.now();
    DateTime days(int n) => DateTime(today.year, today.month, today.day + n);
    when(mockRoutinesRepository.watchAllDrift()).thenAnswer(
      (_) => Stream.value([
        Routine(id: 11, name: 'Finished block', start: days(-90), end: days(-30)),
        Routine(id: 12, name: 'A plan', isTemplate: true),
        Routine(id: 13, name: 'Next block', start: days(10), end: days(70)),
        Routine(id: 14, name: 'Kraft A', start: days(-14), end: days(69)),
      ]),
    );
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(renderWidget());
    await tester.pumpAndSettle();

    double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
    expect(top('routines-running'), lessThan(top('routines-upcoming')));
    expect(top('routines-upcoming'), lessThan(top('routines-plans')));
    expect(top('routines-plans'), lessThan(top('routines-past')));

    final running = find.byKey(const ValueKey('routine-running-14'));
    expect(find.descendant(of: running, matching: find.text('NOW')), findsOneWidget);
    expect(find.descendant(of: running, matching: find.text('Week 3 of 12')), findsOneWidget);
    expect(find.descendant(of: running, matching: find.text('Kraft A')), findsOneWidget);
    // A plan shows its length, not dates
    final plan = find.byKey(const ValueKey('routine-12'));
    expect(find.descendant(of: plan, matching: find.textContaining('weeks')), findsOneWidget);

    // The numbers of the running program come first and open its sessions
    expect(top('routines-stats'), lessThan(top('routine-running-14')));
    await tester.tap(find.byKey(const ValueKey('routines-stat-week')));
    await tester.pumpAndSettle();
    final sheet = find.byKey(const ValueKey('routines-sessions-sheet'));
    expect(find.descendant(of: sheet, matching: find.text('Kraft A')), findsOneWidget);
    expect(find.text('No training of this program yet.'), findsOneWidget);
  });

  testWidgets('Tests the localization of dates - EN', (WidgetTester tester) async {
    await tester.pumpWidget(renderWidget());
    await tester.pumpAndSettle();

    expect(find.text('11/1/2024 - 12/1/2024'), findsOneWidget);
    expect(find.text('5/5/2024 - 6/6/2024'), findsOneWidget);
  });

  testWidgets('Tests the localization of dates - DE', (WidgetTester tester) async {
    await tester.pumpWidget(renderWidget(locale: 'de'));
    await tester.pumpAndSettle();

    expect(find.text('1.11.2024 - 1.12.2024'), findsOneWidget);
    expect(find.text('5.5.2024 - 6.6.2024'), findsOneWidget);
  });
}
