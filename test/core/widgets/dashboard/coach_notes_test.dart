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
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:wger/core/network/base_provider.dart';
import 'package:wger/core/network/wger_base.dart';
import 'package:wger/core/shared_preferences.dart';
import 'package:wger/core/widgets/dashboard/coach_notes.dart';
import 'package:wger/features/teams/coach_chat_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

void main() {
  final now = DateTime.utc(2026, 12, 4, 12);
  const lions = (id: 4, name: 'Lions');

  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  CoachNote note(int id, {bool own = false}) => CoachNote(
    id: id,
    text: 'Note $id',
    created: DateTime.utc(2026, 11, 20 - id),
    team: 'Lions',
    teamId: lions.id,
    author: own ? 'Me' : 'Mia',
    fromAthlete: own,
  );

  Future<void> storeSeen(Map<int, DateTime> seen) => SharedPreferencesAsync().setString(
    PREFS_COACH_NOTES_SEEN,
    jsonEncode({for (final e in seen.entries) '${e.key}': e.value.toIso8601String()}),
  );

  Widget render(Future<CoachChat> Function() chat) => ProviderScope(
    overrides: [
      coachNotesSignalProvider.overrideWith((ref) => Stream.value('')),
      coachChatFetcherProvider.overrideWithValue(chat),
      coachNotesClockProvider.overrideWithValue(() => now),
    ],
    child: const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: DashboardCoachChat()),
    ),
  );

  test('a note is read from the API row, the chat fields with defaults', () {
    final row = {
      'id': 3,
      'text': 'Great squats',
      'created': '2026-11-21T09:00:00Z',
      'team': 'Lions',
      'author': 'Mia Berg',
    };
    final plain = CoachNote.fromJson(row);
    expect(
      (plain.id, plain.text, plain.team, plain.author, plain.teamId, plain.fromAthlete),
      (3, 'Great squats', 'Lions', 'Mia Berg', null, false),
    );
    expect(plain.reaction, '');

    final chat = CoachNote.fromJson({
      ...row,
      'team_id': 4,
      'from_athlete': true,
      'reaction': 'heart',
    });
    expect((chat.teamId, chat.fromAthlete, chat.reaction), (4, true, 'heart'));
  });

  group('fetcher', () {
    Future<CoachChat> fetch(http.Response Function(http.Request) answer) {
      final container = ProviderContainer.test(
        overrides: [
          wgerBaseProvider.overrideWithValue(
            WgerBaseProvider(
              serverUrl: 'https://example.com',
              client: MockClient((request) async => answer(request)),
            ),
          ),
        ],
      );
      return container.read(coachChatFetcherProvider)();
    }

    test('the chat brings the teams and the notes of both sides', () async {
      final chat = await fetch(
        (request) => http.Response(
          jsonEncode({
            'teams': [
              {'id': 4, 'name': 'Lions'},
            ],
            'messages': [
              {
                'id': 2,
                'text': 'Thanks',
                'created': '2026-12-01T09:00:00Z',
                'team': 'Lions',
                'team_id': 4,
                'author': 'Me',
                'from_athlete': true,
                'reaction': '',
              },
            ],
          }),
          200,
        ),
      );
      expect(chat.teams, [lions]);
      expect(chat.notes.single.fromAthlete, isTrue);
      expect(chat.canAnswer, isTrue);
    });

    test("a server without the chat gives the coaches' notes, nothing to write to", () async {
      final paths = <String>[];
      final chat = await fetch((request) {
        paths.add(request.url.path);
        if (request.url.path.endsWith('/coach-chat/')) {
          return http.Response('{"detail": "Not found."}', 404);
        }
        return http.Response(
          jsonEncode([
            {
              'id': 1,
              'text': 'Great squats',
              'created': '2026-12-01T09:00:00Z',
              'team': 'Lions',
              'author': 'Mia',
            },
          ]),
          200,
        );
      });
      expect(paths, ['/api/v2/coach-chat/', '/api/v2/coach-notes/']);
      expect(chat.notes.single.text, 'Great squats');
      expect(chat.canAnswer, isFalse);
    });
  });

  test('the chat loads again when the synced notes change', () async {
    final signal = StreamController<String>();
    var fetched = 0;
    final container = ProviderContainer.test(
      overrides: [
        coachNotesSignalProvider.overrideWith((ref) => signal.stream),
        coachChatFetcherProvider.overrideWithValue(() async {
          fetched++;
          return CoachChat(notes: [note(fetched)]);
        }),
      ],
    );
    final subscription = container.listen(coachChatProvider, (_, _) {});
    await container.read(coachChatProvider.future);
    expect(fetched, 1);

    signal.add('1|2026-11-28|7');
    await Future<void>.delayed(Duration.zero);
    final chat = await container.read(coachChatProvider.future);
    expect(fetched, 2);
    expect(chat.notes.single.text, 'Note 2');

    // The same state again loads nothing
    signal.add('1|2026-11-28|7');
    await Future<void>.delayed(Duration.zero);
    await container.read(coachChatProvider.future);
    expect(fetched, 2);

    subscription.close();
    await signal.close();
  });

  test("unread are the coaches' notes not read in the chat, never the own ones", () {
    final chat = CoachChat(notes: [note(1, own: true), note(2), note(3)]);
    expect(unreadCoachNotes(chat, {3: now}).map((n) => n.id), [2]);
  });

  testWidgets('Home shows how many notes are new and the newest of them', (tester) async {
    await storeSeen({3: now});
    await tester.pumpWidget(
      render(
        () async =>
            CoachChat(teams: [lions], notes: [note(7, own: true), note(1), note(2), note(3)]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('YOUR COACHES'), findsOneWidget);
    expect(find.text('2 new notes'), findsOneWidget);
    expect(find.text('Mia: Note 1'), findsOneWidget);
    expect(find.text('Note 2'), findsNothing);
  });

  testWidgets('Home without new notes: no hint, the own newest note as "You"', (tester) async {
    await storeSeen({2: now});
    await tester.pumpWidget(
      render(() async => CoachChat(teams: [lions], notes: [note(1, own: true), note(2)])),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('coach-chat-unread')), findsNothing);
    expect(find.text('You: Note 1'), findsOneWidget);
  });

  testWidgets('Home invites to write with a team but no notes', (tester) async {
    await tester.pumpWidget(render(() async => const CoachChat(teams: [lions])));
    await tester.pumpAndSettle();

    expect(find.text('Write to your coaches'), findsOneWidget);
  });

  testWidgets('nothing on Home without a team and notes or without a connection', (
    tester,
  ) async {
    await tester.pumpWidget(render(() async => const CoachChat()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard-coach-chat')), findsNothing);

    await tester.pumpWidget(render(() async => throw Exception('offline')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard-coach-chat')), findsNothing);
  });

  testWidgets('a tap opens the chat, which marks the notes read and clears the hint', (
    tester,
  ) async {
    await storeSeen({99: now});
    await tester.pumpWidget(
      render(() async => CoachChat(teams: [lions], notes: [note(1), note(2)])),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 new notes'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('coach-chat-open')));
    await tester.pumpAndSettle();
    expect(find.byType(CoachChatScreen), findsOneWidget);
    final stored = jsonDecode((await SharedPreferencesAsync().getString(PREFS_COACH_NOTES_SEEN))!);
    expect(stored, {'1': now.toIso8601String(), '2': now.toIso8601String()});

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('coach-chat-unread')), findsNothing);
  });
}
