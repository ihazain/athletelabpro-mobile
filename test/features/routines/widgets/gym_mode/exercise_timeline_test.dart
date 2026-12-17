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

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/features/exercises/models/exercise.dart';
import 'package:wger/features/routines/models/set_config_data.dart';
import 'package:wger/features/routines/models/slot_data.dart';
import 'package:wger/features/routines/models/slot_entry.dart';
import 'package:wger/features/routines/widgets/gym_mode/exercise_timeline.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

import '../../../../../test_data/exercises.dart';

SetConfigData config(
  Exercise exercise, {
  num? sets,
  String? short,
  String full = '',
  SlotEntryType type = SlotEntryType.normal,
  num? reps,
  num? maxReps,
  num? weight,
}) {
  return SetConfigData(
    exerciseId: exercise.id,
    slotEntryId: 1,
    exercise: exercise,
    nrOfSets: sets,
    textReprShort: short,
    textRepr: full,
    type: type,
    repetitions: reps,
    maxRepetitions: maxReps,
    weight: weight,
  );
}

/// A normal slot, a superset of two exercises and another normal slot
List<SlotData> slots() => [
  SlotData(
    setConfigs: [
      config(
        testBenchPress,
        sets: 3,
        short: '5 × 80 kg',
        full: '3 Sets, 5 × 80 kg',
        reps: 5,
        weight: 80,
      ),
    ],
  ),
  SlotData(
    isSuperset: true,
    setConfigs: [
      config(testDeadLift, sets: 3, short: '3', reps: 8, maxReps: 10),
      config(testSquats, sets: 3, short: '10'),
      config(testDeadLift, sets: 3, short: '3'),
      config(testSquats, sets: 1, short: '8', type: SlotEntryType.dropset),
    ],
  ),
  SlotData(
    setConfigs: [config(testSideRaises, short: '', full: '12 × 10 kg')],
  ),
];

void main() {
  test('setLine puts the sets before the short text', () {
    expect(setLine(config(testBenchPress, sets: 3, short: '5 × 80 kg')), '3 × 5 × 80 kg');
    expect(setLine(config(testBenchPress, sets: 2.5, short: '5')), '2.5 × 5');
    expect(setLine(config(testBenchPress, sets: 1, short: '5 × 80 kg')), '5 × 80 kg');
    expect(setLine(config(testBenchPress, short: '5 × 80 kg')), '5 × 80 kg');
    expect(
      setLine(config(testBenchPress, sets: 2, short: '8', type: SlotEntryType.dropset)),
      '2 × 8 (DROPSET)',
    );
  });

  test('setLine falls back to the full text without a short one', () {
    expect(
      setLine(config(testBenchPress, sets: 3, full: '3 Sets, 5 × 80 kg')),
      '3 Sets, 5 × 80 kg',
    );
    expect(setLine(config(testBenchPress, sets: 3, short: '', full: 'full')), 'full');
  });

  test('timelineRows letters the slots and numbers the exercises of a superset', () {
    final rows = timelineRows(slots());

    expect(rows.map((row) => row.label), ['A', 'B1', 'B2', 'C']);
    expect(rows.map((row) => row.block), [0, 1, 1, 2]);
    expect(rows.map((row) => row.exercise.id), [
      testBenchPress.id,
      testDeadLift.id,
      testSquats.id,
      testSideRaises.id,
    ]);
    // Repeated lines of an exercise show once, different ones each
    expect(rows[1].lines, ['3 × 3']);
    expect(rows[2].lines, ['3 × 10', '8 (DROPSET)']);
    expect(rows[3].lines, ['12 × 10 kg']);
    expect(rows[0].color, blockColors[0]);
    expect(rows[2].color, blockColors[1]);
  });

  test('timelineRows wraps around after Z and after the last colour', () {
    final many = List.generate(
      27,
      (_) => SlotData(setConfigs: [config(testBenchPress, short: '5')]),
    );
    final rows = timelineRows(many);

    expect(rows[25].label, 'Z');
    expect(rows[26].label, 'A');
    expect(rows[8].color, blockColors[0]);
  });

  testWidgets('ExerciseTimeline shows a row per exercise with name, label and sets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ExerciseTimeline(slots())),
      ),
    );

    for (final label in ['A', 'B1', 'B2', 'C']) {
      expect(find.byKey(ValueKey('timeline-row-$label')), findsOneWidget);
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text(testBenchPress.getTranslation('en').name), findsOneWidget);
    // "3 Sets" over "5 Reps" left of the ring, the name and the weight right of it
    expect(find.text('3 Sets'), findsOneWidget);
    expect(find.text('5 Reps'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);
    // Both deadlift configurations of the superset add up, the range of repetitions
    expect(find.text('6 Sets'), findsOneWidget);
    expect(find.text('8-10 Reps'), findsOneWidget);
    expect(find.text('Dropset'), findsOneWidget);

    final sets = tester.getRect(find.text('3 Sets'));
    final ring = tester.getRect(find.text('A'));
    final name = tester.getRect(find.text(testBenchPress.getTranslation('en').name));
    expect(sets.right, lessThan(ring.left));
    expect(name.left, greaterThan(ring.right));
  });
}
