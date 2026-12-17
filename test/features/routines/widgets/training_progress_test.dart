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
import 'package:mockito/mockito.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:wger/core/app_settings_notifier.dart';
import 'package:wger/features/account/providers/user_profile_repository.dart';
import 'package:wger/features/exercises/providers/exercises_notifier.dart';
import 'package:wger/features/measurements/models/measurement_category.dart';
import 'package:wger/features/measurements/models/measurement_entry.dart';
import 'package:wger/features/measurements/providers/measurement_notifier.dart';
import 'package:wger/features/measurements/providers/measurement_repository.dart';
import 'package:wger/features/measurements/widgets/measurement_tile.dart';
import 'package:wger/features/routines/models/log.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/workout_session_repository.dart';
import 'package:wger/features/routines/widgets/training_health.dart';
import 'package:wger/features/routines/widgets/training_progress.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

import '../../../../test_data/exercises.dart';
import '../../../../test_data/measurements.dart';
import '../../../../test_data/profile.dart';
import '../../../helpers/measurement_chart_buckets.dart';
import '../../../helpers/measurement_repository_stubs.dart';
import '../../measurements/widgets/categories_test.mocks.dart';

class _Exercises extends Exercises {
  @override
  Stream<ExerciseState> build() => Stream.value(ExerciseState(getTestExercises()));
}

class _Sessions implements WorkoutSessionRepository {
  _Sessions(this.sessions);

  final List<WorkoutSession> sessions;

  @override
  Stream<List<WorkoutSession>> watchAllDrift() => Stream.value(sessions);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  // A Wednesday
  final today = DateTime(2026, 11, 18, 15);

  WorkoutSession on(DateTime day, List<(int, num, num)> sets) => WorkoutSession(
    routineId: 1,
    datetimeStart: DateTime.utc(day.year, day.month, day.day, 12),
    logs: [
      for (final (exercise, weight, reps) in sets)
        Log(exerciseId: exercise, routineId: 1, weight: weight, repetitions: reps, date: day),
    ],
  );

  late MockMeasurementRepository repo;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    repo = MockMeasurementRepository();
  });

  Widget render(
    List<WorkoutSession> sessions, {
    List<MeasurementCategory> categories = const [],
    Map<String, List<MeasurementEntry>> entries = const {},
    bool health = false,
  }) {
    stubMeasurementReads(repo, categories, entries);
    final profiles = MockUserProfileRepository();
    when(profiles.watchDrift()).thenAnswer((_) => Stream.value(tUserProfile1));

    return ProviderScope(
      overrides: [
        measurementRepositoryProvider.overrideWithValue(repo),
        userProfileRepositoryProvider.overrideWithValue(profiles),
        appSettingsPrefsProvider.overrideWithValue(SharedPreferencesAsync()),
        measurementChartBucketsProvider.overrideWith(chartBucketsFrom(entries)),
        measurementGroupBucketsProvider.overrideWith(groupBucketsFrom(categories, entries)),
        workoutSessionRepositoryProvider.overrideWithValue(_Sessions(sessions)),
        exercisesProvider.overrideWith(_Exercises.new),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: health ? const TrainingHealthView() : TrainingProgressView(today: today),
        ),
      ),
    );
  }

  testWidgets('the sessions against the weeks before and each exercise with its change', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      render([
        on(DateTime(2026, 10, 1), [(1, 100, 5)]),
        on(DateTime(2026, 11, 2), [(1, 100, 5), (1, 100, 5)]),
        on(DateTime(2026, 11, 16), [(1, 110, 5)]),
      ]),
    );
    await tester.pumpAndSettle();

    final sessions = find.byKey(const ValueKey('progress-sessions'));
    expect(find.descendant(of: sessions, matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: sessions, matching: find.text('+1')), findsOneWidget);
    final sets = find.byKey(const ValueKey('progress-sets'));
    expect(find.descendant(of: sets, matching: find.text('3')), findsOneWidget);
    expect(find.descendant(of: sets, matching: find.text('+2')), findsOneWidget);

    final bench = find.byKey(const ValueKey('progress-exercise-1'));
    expect(find.descendant(of: bench, matching: find.text('Bench press')), findsOneWidget);
    expect(find.descendant(of: bench, matching: find.text('110 kg × 5 · Nov 16')), findsOneWidget);
    expect(find.descendant(of: bench, matching: find.text('+10 %')), findsOneWidget);
    expect(find.byKey(const ValueKey('progress-no-exercises')), findsNothing);

    // The best gain leads, large; the week as a goal ring with streak and new bests
    expect(find.byKey(const ValueKey('progress-lead-change')), findsOneWidget);
    final goal = find.byKey(const ValueKey('progress-week-goal'));
    expect(find.descendant(of: goal, matching: find.text('1')), findsWidgets);
    final streak = find.byKey(const ValueKey('progress-streak'));
    expect(find.descendant(of: streak, matching: find.text('1')), findsOneWidget);
    final bests = find.byKey(const ValueKey('progress-bests'));
    expect(find.descendant(of: bests, matching: find.text('New bests')), findsOneWidget);
  });

  testWidgets('without logged sets a note instead of the exercises', (tester) async {
    await tester.pumpWidget(render(const []));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('progress-no-exercises')), findsOneWidget);
  });

  testWidgets('the values of watch and phone as tiles, the body measures not', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      render(
        const [],
        categories: [...getMeasurementCategories(), ...getBloodPressureGroup()],
        entries: {...getMeasurementEntries(), ...getBloodPressureEntries()},
        health: true,
      ),
    );
    await tester.pumpAndSettle();

    // One tile for the group, its components live behind it
    expect(find.byType(MeasurementTile), findsOneWidget);
    expect(find.text('Blood pressure'), findsOneWidget);
    expect(find.text('Body fat'), findsNothing);
  });
}
