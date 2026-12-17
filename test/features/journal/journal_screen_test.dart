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
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:wger/core/widgets/share_toggle.dart';
import 'package:wger/features/journal/models/journal_entry.dart';
import 'package:wger/features/journal/providers/journal_repository.dart';
import 'package:wger/features/journal/providers/journal_settings.dart';
import 'package:wger/features/journal/screens/journal_review_screen.dart';
import 'package:wger/features/journal/screens/journal_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

final today = DateTime.utc(2026, 11, 19);

/// The journal in a list, without a database
class FakeJournalRepository implements JournalRepository {
  final List<JournalEntry> entries = [];
  final _changes = StreamController<List<JournalEntry>>.broadcast();
  var _ids = 0;

  List<JournalEntry> get _sorted => [...entries]..sort((a, b) => b.date.compareTo(a.date));

  @override
  Stream<List<JournalEntry>> watchAll() async* {
    yield _sorted;
    yield* _changes.stream;
  }

  @override
  Future<void> save(JournalEntry entry) async {
    entries.removeWhere((e) => e.id != null && e.id == entry.id);
    if (!entry.isEmpty) {
      entries.add(
        JournalEntry(
          id: entry.id ?? 'id-${_ids++}',
          date: entry.date,
          note: entry.note,
          mood: entry.mood,
          energy: entry.energy,
          sleep: entry.sleep,
          soreness: entry.soreness,
          stress: entry.stress,
          sleepHours: entry.sleepHours,
          eveningMood: entry.eveningMood,
          eveningEnergy: entry.eveningEnergy,
          strain: entry.strain,
          shared: entry.shared,
        ),
      );
    }
    _changes.add(_sorted);
  }

  @override
  Future<void> delete(String id) async {
    entries.removeWhere((e) => e.id == id);
    _changes.add(_sorted);
  }
}

Future<void> openTools(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('journal-title')));
  await tester.pumpAndSettle();
}

/// The editor is taller than the default test screen, so "Done" gets a taller one
Future<void> tapDone(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('journal-done')));
}

void main() {
  late FakeJournalRepository repository;

  setUp(() {
    repository = FakeJournalRepository();
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  Widget page() => ProviderScope(
    overrides: [journalRepositoryProvider.overrideWithValue(repository)],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: JournalPage(today: today),
    ),
  );

  testWidgets('today on top, then earlier days newest first, one bullet per line', (
    tester,
  ) async {
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 10), note: 'Long ago'));
    await repository.save(
      JournalEntry(date: DateTime.utc(2026, 11, 17), note: 'Intervals\nFelt fast', mood: 5),
    );

    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    expect(find.text('How was today? Tap to write.'), findsOneWidget);
    double top(String day) => tester.getTopLeft(find.byKey(ValueKey('journal-day-$day'))).dy;
    expect(top('2026-11-19'), lessThan(top('2026-11-17')));
    expect(top('2026-11-17'), lessThan(top('2026-11-10')));
    // The month heading stands above its first day
    expect(tester.getTopLeft(find.text('NOVEMBER 2026')).dy, lessThan(top('2026-11-19')));
    expect(find.text('Intervals'), findsOneWidget);
    // The entries sit one step in from the date line
    final dayLeft = tester.getTopLeft(find.byKey(const ValueKey('journal-day-2026-11-17'))).dx;
    expect(tester.getTopLeft(find.text('Intervals')).dx, greaterThan(dayLeft + 24));
    expect(find.text('Felt fast'), findsOneWidget);
    final bar = tester.widget<JournalRatingBar>(find.byType(JournalRatingBar));
    expect((bar.label, bar.value), ('Mood', 5.0));
  });

  testWidgets('a tap on the date line of a day opens that day', (tester) async {
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 17), note: 'Intervals'));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tuesday').first);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journal-note')), findsOneWidget);
    expect(find.text('Intervals'), findsWidgets);
  });

  testWidgets('writing today in place stores the note and the ratings', (tester) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    await tester.tap(find.text('How was today? Tap to write.'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('journal-note')), 'Gym\nSlept badly');
    await tester.tap(find.byKey(const ValueKey('journal-rating-Sleep-2')));
    await tester.pump();
    await tapDone(tester);
    await tester.pumpAndSettle();

    final entry = repository.entries.single;
    expect(entry.date, today);
    expect(entry.blocks.map((b) => b.text), ['Gym', 'Slept badly']);
    expect(entry.sleep, 2);
    expect(entry.mood, isNull);
    expect(find.text('Slept badly'), findsOneWidget);
    expect(find.byKey(const ValueKey('journal-note')), findsNothing);
  });

  testWidgets('nested lines show indented, the bars can be hidden and the choice is kept', (
    tester,
  ) async {
    await repository.save(
      JournalEntry(date: today, note: 'Training\n  Squats heavy\n    PR', sleep: 3, energy: 4),
    );
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    double left(String text) => tester.getTopLeft(find.text(text)).dx;
    expect(left('Training'), lessThan(left('Squats heavy')));
    expect(left('Squats heavy'), lessThan(left('PR')));
    expect(find.byType(JournalRatingBar), findsNWidgets(2));

    await openTools(tester);
    await tester.tap(find.byKey(const ValueKey('journal-toggle-ratings')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalRatingBar), findsNothing);
    expect(await SharedPreferencesAsync().getBool(JournalShowRatings.prefKey), isFalse);
  });

  testWidgets('the indent buttons nest the line of the cursor', (tester) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    await tester.tap(find.text('How was today? Tap to write.'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('journal-note')), 'Run\nIntervals');
    await tester.tap(find.byKey(const ValueKey('journal-indent')));
    await tapDone(tester);
    await tester.pumpAndSettle();

    final blocks = repository.entries.single.blocks;
    expect(blocks.map((b) => (b.level, b.text)), [(0, 'Run'), (1, 'Intervals')]);
  });

  testWidgets('the calendar jumps to a day without entry, ready to write', (tester) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('journal-day-2026-11-05')), findsNothing);

    await openTools(tester);
    await tester.tap(find.byKey(const ValueKey('journal-jump')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journal-day-2026-11-05')), findsOneWidget);
    expect(find.text('How was today? Tap to write.'), findsNWidgets(2));
  });

  testWidgets('the review shows the written days, the averages and the change', (tester) async {
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 10), sleep: 2));
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 16), sleep: 4, mood: 3));
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 18), sleep: 2));

    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    await openTools(tester);
    await tester.tap(find.byKey(const ValueKey('journal-review')));
    await tester.pumpAndSettle();

    expect(find.byType(JournalReviewScreen), findsOneWidget);
    expect(find.text('2 of 4 days written'), findsOneWidget);
    final bars = tester.widgetList<JournalRatingBar>(find.byType(JournalRatingBar));
    expect(bars.map((b) => (b.label, b.value)), [('Mood', 3.0), ('Sleep', 3.0)]);
    // Sleep was 2 the week before
    expect(find.text('+1.0'), findsOneWidget);
    final next = tester.widget<IconButton>(find.byKey(const ValueKey('journal-review-next')));
    expect(next.onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('journal-review-previous')));
    await tester.pumpAndSettle();
    expect(find.text('1 of 7 days written'), findsOneWidget);
  });

  testWidgets('sharing a day with the coach is off until switched on, then marked', (
    tester,
  ) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    await tester.tap(find.text('How was today? Tap to write.'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('journal-note')), 'Knee hurts');
    final share = find.byKey(const ValueKey('journal-share'));
    expect(tester.widget<ShareIconToggle>(share).value, isFalse);
    await tester.ensureVisible(share);
    await tester.tap(share);
    await tester.pump();
    await tapDone(tester);
    await tester.pumpAndSettle();

    expect(repository.entries.single.shared, isTrue);
    expect(find.byKey(const ValueKey('journal-shared-mark')), findsOneWidget);
    expect(find.text('Shared'), findsOneWidget);
  });

  testWidgets('the tools stay hidden until the title is tapped, a second tap hides them', (
    tester,
  ) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    const tools = ['journal-toggle-ratings', 'journal-review', 'journal-jump'];
    for (final key in tools) {
      expect(find.byKey(ValueKey(key)), findsNothing, reason: key);
    }
    await openTools(tester);
    for (final key in tools) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    await openTools(tester);
    expect(find.byKey(const ValueKey('journal-jump')), findsNothing);
  });

  testWidgets('today offers the morning and the evening check-in, each ticked once filled', (
    tester,
  ) async {
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    Icon avatar(String key) => tester.widget<Icon>(
      find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Icon)),
    );
    expect(avatar('journal-checkin-morning').icon, Icons.wb_sunny_outlined);

    // The morning check-in opens the morning questions only
    await tester.tap(find.byKey(const ValueKey('journal-checkin-morning')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('journal-rating-Stress-4')), findsOneWidget);
    expect(find.byKey(const ValueKey('journal-rating-Day strain-4')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('journal-sleep-hours-plus')));
    await tester.tap(find.byKey(const ValueKey('journal-sleep-hours-minus')));
    await tester.tap(find.byKey(const ValueKey('journal-rating-Stress-4')));
    await tester.pump();
    await tapDone(tester);
    await tester.pumpAndSettle();

    var entry = repository.entries.single;
    expect((entry.sleepHours, entry.stress, entry.hasEvening), (7.0, 4, false));
    expect(find.text('7 h sleep'), findsOneWidget);
    expect(avatar('journal-checkin-morning').icon, Icons.check_circle);
    expect(avatar('journal-checkin-evening').icon, Icons.nightlight_outlined);

    // The evening check-in keeps the morning values
    await tester.tap(find.byKey(const ValueKey('journal-checkin-evening')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('journal-rating-Stress-4')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('journal-rating-evening-Mood-2')));
    await tester.tap(find.byKey(const ValueKey('journal-rating-Day strain-5')));
    await tester.pump();
    await tapDone(tester);
    await tester.pumpAndSettle();

    entry = repository.entries.single;
    expect((entry.eveningMood, entry.strain, entry.mood, entry.stress), (2, 5, null, 4));
    expect(avatar('journal-checkin-evening').icon, Icons.check_circle);
  });

  testWidgets('an earlier day unfolds both check-ins, in the evening today the evening one', (
    tester,
  ) async {
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 17), note: 'Before'));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Before'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('journal-rating-Stress-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('journal-rating-Day strain-1')), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [journalRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: JournalPage(today: DateTime(2026, 11, 19, 20)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('How was today? Tap to write.'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('journal-rating-Stress-1')), findsNothing);
    expect(find.byKey(const ValueKey('journal-rating-Day strain-1')), findsOneWidget);
  });
}
