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
import 'package:wger/core/network/auth_credentials_storage.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/measurements/models/measurement_category.dart';
import 'package:wger/features/measurements/models/measurement_entry.dart';
import 'package:wger/features/measurements/models/unit_conversion.dart';
import 'package:wger/features/measurements/providers/body_weight_provider.dart';
import 'package:wger/features/measurements/providers/measurement_notifier.dart';
import 'package:wger/features/measurements/providers/measurement_repository.dart';
import 'package:wger/features/measurements/widgets/body_weight_quick_card.dart';
import 'package:wger/features/nutrition/models/fuel_calculator.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';

/// The amounts of one drink to pick from, in ml
const drinkSizes = [250, 500, 750, 1000];

/// Id of the user's hydration category: derived from user and type, the same on every device
final hydrationCategoryIdProvider = FutureProvider<String?>((ref) async {
  final userId = await ref.read(authCredentialsStorageProvider).dbOwnerUserId();
  return userId == null ? null : deterministicCategoryId(userId, MetricType.hydration);
});

/// The drinks of [day] (a local calendar day), newest first
final drinksOnProvider = StreamProvider.family<List<MeasurementEntry>, DateTime>((ref, day) {
  final id = ref.watch(hydrationCategoryIdProvider).value;
  if (id == null) {
    return Stream.value(const []);
  }
  return ref
      .read(measurementRepositoryProvider)
      .watchEntries(id, limit: 60)
      .map(
        (entries) => [
          for (final entry in entries)
            if (_sameDay(entry.date.toLocal(), day)) entry,
        ],
      );
});

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Millilitres drunk on [day] (a local calendar day)
final drunkOnProvider = Provider.family<AsyncValue<int>, DateTime>(
  (ref, day) => ref
      .watch(drinksOnProvider(day))
      .whenData((drinks) => drinks.fold<double>(0, (sum, e) => sum + e.value).round()),
);

/// Today's energy and fluid goal: from the last body weight and today's training
final todayTargetsProvider = Provider<({int kcal, int fluid})>((ref) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final zone = ref.watch(userProfileProvider).value?.timeZone;
  final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];
  final minutes = sessions
      .where((s) => s.localDayIn(zone) == today)
      .fold<int>(0, (sum, s) => sum + (s.duration?.inMinutes ?? 0));
  final category = ref.watch(bodyWeightCategoryOnlyProvider).value;
  final latest = category == null ? null : ref.watch(latestBodyWeightProvider(category.id!)).value;
  final weight = latest?.valueIn('kg', categoryUnit: category!.unit) ?? 75.0;
  return dailyTargets(weight, minutes);
});

/// Takes back the newest drink of today
Future<void> undoDrink(WidgetRef ref) async {
  final now = DateTime.now();
  final drinks = ref.read(drinksOnProvider(DateTime(now.year, now.month, now.day))).value;
  final newest = drinks == null || drinks.isEmpty ? null : drinks.first;
  if (newest?.id != null) {
    await ref.read(measurementProvider.notifier).deleteEntry(newest!.id!);
  }
}

/// Logs a drink of [ml], creating the hydration category on the first one
Future<void> logDrink(WidgetRef ref, int ml) async {
  final userId = await ref.read(authCredentialsStorageProvider).dbOwnerUserId();
  if (userId == null) {
    return;
  }
  final id = deterministicCategoryId(userId, MetricType.hydration);
  final notifier = ref.read(measurementProvider.notifier);
  final categories = ref.read(measurementCategoriesProvider).value ?? const [];
  if (!categories.any((category) => category.id == id)) {
    await notifier.addCategory(MeasurementCategory.forMetricType(userId, MetricType.hydration));
  }
  await notifier.addEntry(
    MeasurementEntry(categoryId: id, date: DateTime.now(), value: ml, notes: ''),
  );
}
