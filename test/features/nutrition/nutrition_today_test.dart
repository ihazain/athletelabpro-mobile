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
import 'package:wger/features/journal/models/meal_note.dart';
import 'package:wger/features/journal/providers/meal_repository.dart';
import 'package:wger/features/nutrition/providers/nutrition_notifier.dart';
import 'package:wger/features/nutrition/widgets/nutrition_today.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

final today = DateTime.utc(2026, 11, 21);

/// The meals in a list, without a database
class FakeMealRepository implements MealRepository {
  final List<MealNote> meals = [];
  final _changes = StreamController<void>.broadcast();
  var _ids = 0;

  List<MealNote> _of(DateTime day) => meals.where((meal) => meal.date == day).toList();

  @override
  Stream<List<MealNote>> watchDay(DateTime day) async* {
    yield _of(day);
    await for (final _ in _changes.stream) {
      yield _of(day);
    }
  }

  @override
  Stream<List<MealNote>> watchRange(DateTime first, DateTime last) async* {
    List<MealNote> of() =>
        meals.where((meal) => !meal.date.isBefore(first) && !meal.date.isAfter(last)).toList();
    yield of();
    await for (final _ in _changes.stream) {
      yield of();
    }
  }

  @override
  Future<void> add(MealNote meal) async {
    meals.add(
      MealNote(
        id: 'm${_ids++}',
        date: meal.date,
        meal: meal.meal,
        text: meal.text,
        size: meal.size,
        calories: meal.calories,
        shared: meal.shared,
      ),
    );
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    meals.removeWhere((meal) => meal.id == id);
    _changes.add(null);
  }
}

class _NoPlans extends NutritionNotifier {
  @override
  Stream<NutritionState> build() => Stream.value(const NutritionState());
}

void main() {
  late FakeMealRepository repository;

  setUp(() => repository = FakeMealRepository());

  Widget page() => ProviderScope(
    overrides: [
      mealRepositoryProvider.overrideWithValue(repository),
      nutritionProvider.overrideWith(_NoPlans.new),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(child: NutritionToday(today: today)),
        floatingActionButton: LogMealButton(today: today),
      ),
    ),
  );

  testWidgets('a meal is logged roughly and listed in the order of the day', (tester) async {
    await repository.add(MealNote(date: today, meal: 'dinner', text: 'Pasta'));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nutrition-current-plan')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('meal-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('meal-kind-breakfast')));
    await tester.enterText(find.byKey(const ValueKey('meal-text')), ' Oats with berries ');
    await tester.enterText(find.byKey(const ValueKey('meal-calories')), '650');
    await tester.tap(find.text('Large'));
    await tester.tap(find.byKey(const ValueKey('meal-share')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('meal-save')));
    await tester.pumpAndSettle();

    final meal = repository.meals.last;
    expect(
      (meal.meal, meal.text, meal.size, meal.calories, meal.shared, meal.date),
      (
        'breakfast',
        'Oats with berries',
        'large',
        650,
        true,
        today,
      ),
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Oats with berries'), lessThan(top('Pasta')));
    expect(find.text('Breakfast · Large · ~650 kcal · shared'), findsOneWidget);
    expect(find.byKey(const ValueKey('meal-calories-today')), findsOneWidget);
  });

  testWidgets('without calories the chart asks for them', (tester) async {
    await repository.add(MealNote(date: today, meal: 'lunch', text: 'Rice'));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(
      find.text('Your estimates per day. Add the calories to a meal to see it here.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('meal-calories-today')), findsNothing);
  });

  test('calories add up per day for the last 7 days', () {
    final meals = [
      MealNote(date: today, meal: 'lunch', calories: 600),
      MealNote(date: today, meal: 'dinner', calories: 800),
      MealNote(date: today, meal: 'snack'),
      MealNote(date: DateTime.utc(2026, 11, 15), meal: 'lunch', calories: 500),
      MealNote(date: DateTime.utc(2026, 11, 14), meal: 'lunch', calories: 900),
    ];
    final perDay = caloriesPerDay(meals, today);
    expect(perDay.length, 7);
    expect(perDay.first, (DateTime.utc(2026, 11, 15), 500));
    expect(perDay.last, (today, 1400));
    expect(perDay.map((entry) => entry.$2).reduce((a, b) => a + b), 1900);
  });

  testWidgets('a meal can be deleted', (tester) async {
    await repository.add(MealNote(date: today, meal: 'snack', text: 'Banana'));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(repository.meals, isEmpty);
    expect(find.text('Banana'), findsNothing);
  });
}
