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
import 'package:wger/core/widgets/dashboard/status.dart';
import 'package:wger/features/account/models/user_profile.dart';
import 'package:wger/features/account/providers/user_profile_repository.dart';
import 'package:wger/features/journal/models/journal_entry.dart';
import 'package:wger/features/journal/providers/journal_repository.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/workout_session_repository.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

final today = DateTime.utc(2026, 11, 19);

DateTime ago(int days) => DateTime.utc(today.year, today.month, today.day - days);

class FakeSessions implements WorkoutSessionRepository {
  @override
  Stream<List<WorkoutSession>> watchAllDrift() => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeProfiles implements UserProfileRepository {
  @override
  Stream<UserProfile?> watchDrift() => Stream.value(null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget card(List<JournalEntry> entries) => ProviderScope(
    overrides: [
      journalEntriesProvider.overrideWith((ref) => Stream.value(entries)),
      workoutSessionRepositoryProvider.overrideWithValue(FakeSessions()),
      userProfileRepositoryProvider.overrideWithValue(FakeProfiles()),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(child: DashboardStatusWidget(today: today)),
      ),
    ),
  );

  List<JournalEntry> rated(Iterable<int> days, int value) => [
    for (final day in days) JournalEntry(date: ago(day), mood: value, energy: value, sleep: value),
  ];

  testWidgets('a clearly worse week than the own normal asks for recovery', (tester) async {
    await tester.pumpWidget(
      card([
        for (var day = 7; day < 35; day++) ...rated([day], day.isEven ? 3 : 4),
        ...rated([0, 1, 2], 1),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('status-level-recover')), findsOneWidget);
    expect(find.text('Recovery first'), findsOneWidget);
    // Three days at the bottom of the scale: wellness 0 of 100
    final wellness = find.byKey(const ValueKey('status-wellness'));
    expect(
      find.descendant(of: wellness, matching: find.text('0')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: wellness, matching: find.textContaining('/100', findRichText: true)),
      findsOneWidget,
    );
    // The change to the own normal as a signed number beside the index
    expect(
      find.descendant(of: wellness, matching: find.textContaining('−', findRichText: true)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a baseline the card shows the level without a help text', (tester) async {
    await tester.pumpWidget(card(rated([0, 1], 4)));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('status-level-baseline')), findsOneWidget);
    expect(find.textContaining('Rate mood, energy, sleep and soreness'), findsNothing);
    expect(find.byKey(const ValueKey('status-method')), findsNothing);
  });

  testWidgets("the sleep value is last night's hours from today's check-in", (tester) async {
    final day = DateTime.utc(today.year, today.month, today.day);
    await tester.pumpWidget(card([JournalEntry(date: day, sleep: 4, sleepHours: 7.5)]));
    await tester.pumpAndSettle();

    final sleep = find.byKey(const ValueKey('status-sleep'));
    expect(
      find.descendant(of: sleep, matching: find.text('7.5')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sleep, matching: find.textContaining(' h', findRichText: true)),
      findsOneWidget,
    );
  });

  testWidgets('the chart shows the wellness values', (tester) async {
    await tester.pumpWidget(card(rated([0, 1], 4)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('status-chart')), findsOneWidget);
  });

  testWidgets('without a wellness value there is no empty chart', (tester) async {
    await tester.pumpWidget(card(const []));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('status-level-baseline')), findsOneWidget);
    expect(find.byKey(const ValueKey('status-chart')), findsNothing);
  });

  testWidgets('the method, the levels and the sources open as a sheet', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showStatusMethod(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('status-method-sheet')), findsOneWidget);
    expect(find.textContaining('Rate mood, energy, sleep and soreness'), findsOneWidget);
    expect(find.text('Sources'), findsOneWidget);
    expect(find.textContaining('Saw AE, Main LC, Gastin PB (2016)'), findsOneWidget);
    expect(find.textContaining('not a medical assessment'), findsOneWidget);
  });
}
