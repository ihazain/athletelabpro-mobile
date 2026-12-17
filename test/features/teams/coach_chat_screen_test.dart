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
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:wger/core/widgets/dashboard/coach_notes.dart';
import 'package:wger/features/teams/coach_chat_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

void main() {
  const lions = (id: 4, name: 'Lions');
  const bears = (id: 5, name: 'Bears');

  late List<(int, String)> sent;
  late List<(int, String)> reactions;
  late int fetched;
  late CoachChat chat;
  Object? failure;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    sent = [];
    reactions = [];
    fetched = 0;
    failure = null;
  });

  CoachNote note(int id, {int team = 4, bool own = false, String reaction = ''}) => CoachNote(
    id: id,
    text: 'Note $id',
    created: DateTime.utc(2026, 12, 4 - id, 9),
    team: team == 4 ? 'Lions' : 'Bears',
    teamId: team,
    author: own ? 'Me' : 'Mia',
    fromAthlete: own,
    reaction: reaction,
  );

  Widget render() => ProviderScope(
    overrides: [
      coachNotesSignalProvider.overrideWith((ref) => Stream.value('')),
      coachChatFetcherProvider.overrideWithValue(() async {
        fetched++;
        return chat;
      }),
      coachNoteSenderProvider.overrideWithValue((team, text) async {
        if (failure != null) {
          throw failure!;
        }
        sent.add((team, text));
      }),
      coachNoteReactorProvider.overrideWithValue((id, reaction) async {
        reactions.add((id, reaction));
      }),
    ],
    child: const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CoachChatScreen(),
    ),
  );

  testWidgets("the coaches' notes on the left, the own on the right, newest at the bottom", (
    tester,
  ) async {
    chat = CoachChat(teams: [lions], notes: [note(1, own: true), note(2)]);
    await tester.pumpWidget(render());
    await tester.pumpAndSettle();

    final own = tester.getTopRight(find.text('Note 1'));
    final coach = tester.getTopLeft(find.text('Note 2'));
    expect(own.dy, greaterThan(coach.dy));
    expect(own.dx, greaterThan(tester.getSize(find.byType(CoachChatScreen)).width - 40));
    expect(coach.dx, lessThan(40));
    expect(find.textContaining('Mia · Lions'), findsOneWidget);
  });

  testWidgets("an answer to the athlete's note shows that note above it", (tester) async {
    chat = CoachChat(
      teams: [lions],
      notes: [
        CoachNote.fromJson({
          'id': 7,
          'text': 'Skip lunges tomorrow',
          'created': '2026-12-04T09:00:00Z',
          'team': 'Lions',
          'author': 'Mia',
          'ref_kind': 'session',
          'ref_date': '2026-12-03',
          'ref_text': 'Knee hurt on the last set',
        }),
        note(2),
      ],
    );
    await tester.pumpWidget(render());
    await tester.pumpAndSettle();

    expect(find.text('Dec 3 · Knee hurt on the last set'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('coach-note-quote-7'))).dy,
      lessThan(tester.getTopLeft(find.text('Skip lunges tomorrow')).dy),
    );
    expect(find.byKey(const ValueKey('coach-note-quote-2')), findsNothing);
  });

  testWidgets('a note goes to the team of the newest note and the chat loads again', (
    tester,
  ) async {
    chat = CoachChat(teams: [lions, bears], notes: [note(1, team: 5), note(2)]);
    await tester.pumpWidget(render());
    await tester.pumpAndSettle();
    final loads = fetched;

    await tester.enterText(find.byKey(const ValueKey('coach-chat-text')), '  Knee is better  ');
    await tester.tap(find.byKey(const ValueKey('coach-chat-send')));
    await tester.pumpAndSettle();

    expect(sent, [(5, 'Knee is better')]);
    expect(fetched, loads + 1);
    expect(find.text('Knee is better'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('coach-chat-team-4')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('coach-chat-text')), 'Hi Lions');
    await tester.tap(find.byKey(const ValueKey('coach-chat-send')));
    await tester.pumpAndSettle();
    expect(sent.last, (4, 'Hi Lions'));
  });

  testWidgets('an empty note is not sent', (tester) async {
    chat = const CoachChat(teams: [lions]);
    await tester.pumpWidget(render());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('coach-chat-teams')), findsNothing);
    expect(find.text('Write to your coaches'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('coach-chat-text')), '   ');
    await tester.tap(find.byKey(const ValueKey('coach-chat-send')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
  });

  testWidgets('a failed note keeps the text and says so', (tester) async {
    chat = const CoachChat(teams: [lions]);
    failure = Exception('offline');
    await tester.pumpWidget(render());
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('coach-chat-text')), 'Knee is better');
    await tester.tap(find.byKey(const ValueKey('coach-chat-send')));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't send it. Please check your connection."), findsOneWidget);
    expect(find.text('Knee is better'), findsOneWidget);
  });

  testWidgets("a reaction is chosen under a coach's note, the same again takes it back", (
    tester,
  ) async {
    chat = CoachChat(
      teams: [lions],
      notes: [
        note(1, own: true),
        note(2),
        note(3, reaction: 'done'),
      ],
    );
    await tester.pumpWidget(render());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('coach-note-react-1')), findsNothing);
    final loads = fetched;

    await tester.tap(find.byKey(const ValueKey('coach-note-react-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('coach-reaction-strong')));
    await tester.pumpAndSettle();
    expect(reactions, [(2, 'strong')]);
    expect(fetched, loads + 1);

    expect(find.text('✅'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('coach-note-react-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('coach-reaction-done')));
    await tester.pumpAndSettle();
    expect(reactions.last, (3, ''));
  });

  testWidgets('without a team to write to: the notes only, no reactions', (tester) async {
    chat = CoachChat(notes: [note(1, reaction: 'heart')]);
    await tester.pumpWidget(render());
    await tester.pumpAndSettle();

    expect(find.text('Note 1'), findsOneWidget);
    expect(find.text('❤️'), findsOneWidget);
    expect(find.byKey(const ValueKey('coach-note-react-1')), findsNothing);
    expect(find.byKey(const ValueKey('coach-chat-text')), findsNothing);
  });

  testWidgets('without a connection a hint, no text field', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          coachNotesSignalProvider.overrideWith((ref) => Stream.value('')),
          coachChatFetcherProvider.overrideWithValue(() async => throw Exception('offline')),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CoachChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('The notes load as soon as you are online.'), findsOneWidget);
    expect(find.byKey(const ValueKey('coach-chat-text')), findsNothing);
  });
}
