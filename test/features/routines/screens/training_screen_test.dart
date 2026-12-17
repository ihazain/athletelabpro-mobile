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
import 'package:wger/core/app_settings_notifier.dart';
import 'package:wger/features/account/providers/user_profile_repository.dart';
import 'package:wger/features/exercises/providers/exercises_notifier.dart';
import 'package:wger/features/measurements/providers/measurement_notifier.dart';
import 'package:wger/features/measurements/providers/measurement_repository.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/workout_session_repository.dart';
import 'package:wger/features/routines/screens/routine_list_screen.dart';
import 'package:wger/features/routines/screens/training_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

import '../../../../test_data/exercises.dart';
import '../../../../test_data/profile.dart';
import '../../../helpers/measurement_chart_buckets.dart';
import '../../../helpers/measurement_repository_stubs.dart';
import '../../measurements/widgets/categories_test.mocks.dart';

class _Exercises extends Exercises {
  @override
  Stream<ExerciseState> build() => Stream.value(ExerciseState(getTestExercises()));
}

class _NoSessions implements WorkoutSessionRepository {
  @override
  Stream<List<WorkoutSession>> watchAllDrift() => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('the tab is called Training and opens on the progress', (tester) async {
    final repo = MockMeasurementRepository();
    stubMeasurementReads(repo, const [], const {});
    final profiles = MockUserProfileRepository();
    when(profiles.watchDrift()).thenAnswer((_) => Stream.value(tUserProfile1));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          measurementRepositoryProvider.overrideWithValue(repo),
          userProfileRepositoryProvider.overrideWithValue(profiles),
          appSettingsPrefsProvider.overrideWithValue(SharedPreferencesAsync()),
          measurementChartBucketsProvider.overrideWith(chartBucketsFrom(const {})),
          measurementGroupBucketsProvider.overrideWith(groupBucketsFrom(const [], const {})),
          workoutSessionRepositoryProvider.overrideWithValue(_NoSessions()),
          exercisesProvider.overrideWith(_Exercises.new),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TrainingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Training'), findsOneWidget);
    expect(find.byKey(const ValueKey('training-progress')), findsOneWidget);
    expect(find.byType(RoutineListScreen), findsNothing);
    final progress = tester.getTopLeft(find.byKey(const ValueKey('training-show-progress')));
    final program = tester.getTopLeft(find.byKey(const ValueKey('training-show-program')));
    expect(progress.dx, lessThan(program.dx));
  });
}
