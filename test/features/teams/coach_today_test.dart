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
import 'package:wger/features/teams/coach_today.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

void main() {
  const lions = CoachTeam(
    id: 7,
    name: 'Lions',
    athletes: 12,
    trainedWeek: 9,
    units: [CoachUnit(name: 'Sprints', athletes: 10, trained: 4)],
    attention: [CoachAttention(id: 3, name: 'Anna', noTraining: true)],
  );

  Widget render(List<CoachTeam> teams) => ProviderScope(
    overrides: [coachTodayProvider.overrideWith((ref) async => teams)],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routes: {CoachTodayScreen.routeName: (_) => const CoachTodayScreen()},
      home: const Scaffold(body: CoachTodayCard()),
    ),
  );

  test('a team is read from the API row', () {
    final team = CoachTeam.fromJson({
      'id': 7,
      'name': 'Lions',
      'is_coach': true,
      'athletes': 12,
      'trained_week': 9,
      'running': 1,
      'units_today': [
        {'name': 'Sprints', 'athletes': 10, 'trained': 4},
      ],
      'attention': [
        {'id': 3, 'name': 'Anna', 'last_trained': null, 'reason': 'journal'},
      ],
    });
    expect((team.trainedToday, team.plannedToday), (4, 10));
    expect(team.attention.single.noTraining, isFalse);
  });

  testWidgets('athletes see nothing: no teams, no card', (tester) async {
    await tester.pumpWidget(render(const []));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard-coach-today')), findsNothing);
  });

  testWidgets('a coach sees the team of today and opens it', (tester) async {
    await tester.pumpWidget(render(const [lions]));
    await tester.pumpAndSettle();
    expect(find.text('YOUR TEAMS'), findsOneWidget);
    expect(find.text('Lions'), findsOneWidget);
    expect(find.text('4 of 10 trained'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('coach-team-7')));
    await tester.pumpAndSettle();
    expect(find.text('Sprints'), findsOneWidget);
    expect(find.text('1 athlete needs attention'.toUpperCase()), findsOneWidget);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('No training of the program for a week'), findsOneWidget);
  });
}
