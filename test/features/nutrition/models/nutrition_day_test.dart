/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c)  2026 wger Team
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
import 'package:wger/features/nutrition/models/meal.dart';
import 'package:wger/features/nutrition/models/nutrition_day.dart';
import 'package:wger/features/nutrition/models/nutritional_plan.dart';

void main() {
  // 2026-11-02 is a Monday
  final start = DateTime(2026, 11, 2);

  NutritionalPlan plan() {
    final plan = NutritionalPlan(
      id: 'plan',
      description: 'Season',
      startDate: start,
      goalEnergy: 2500,
      goalProtein: 150,
    );
    plan.days = const [
      NutritionDay(id: 'match', planId: 'plan', order: 1, name: 'Match', weekdays: '6', weeks: '2'),
      NutritionDay(
        id: 'training',
        planId: 'plan',
        order: 2,
        name: 'Training',
        weekdays: '1,3,5',
        goalEnergy: 3000,
      ),
      NutritionDay(id: 'rest', planId: 'plan', order: 3, name: 'Rest'),
    ];
    plan.meals = [
      Meal(id: 'always', plan: 'plan', name: 'Breakfast'),
      Meal(id: 'pre', plan: 'plan', name: 'Pre workout', dayId: 'training'),
      Meal(id: 'light', plan: 'plan', name: 'Light dinner', dayId: 'rest'),
    ];
    return plan;
  }

  group('kinds of day of a nutrition plan', () {
    test('the first day in order whose weekdays and weeks match applies', () {
      final p = plan();
      expect(p.dayFor(start)?.id, 'training');
      expect(p.dayFor(start.add(const Duration(days: 1)))?.id, 'rest');
      // Saturday of week 1 is a rest day, of week 2 the match day
      expect(p.dayFor(DateTime(2026, 11, 7))?.id, 'rest');
      expect(p.dayFor(DateTime(2026, 11, 14))?.id, 'match');
      expect(p.weekOf(DateTime(2026, 11, 8)), 1);
      expect(p.weekOf(DateTime(2026, 11, 9)), 2);
      expect(p.weekOf(DateTime(2026, 10, 1)), 1);
    });

    test('the meals of a date are those of every day and of its kind of day', () {
      final p = plan();
      expect(p.mealsFor(start).map((m) => m.id), ['always', 'pre']);
      expect(p.mealsFor(start.add(const Duration(days: 1))).map((m) => m.id), ['always', 'light']);
    });

    test('a day takes its own goals, empty ones from the plan', () {
      final p = plan();
      final training = p.goalsFor(start);
      expect(training.energy, 3000);
      expect(training.protein, 150);
      expect(p.goalsFor(start.add(const Duration(days: 1))).energy, 2500);
    });

    test('without a kind of day only the meals of every day count', () {
      final p = plan()..days = const [];
      expect(p.dayFor(start), isNull);
      expect(p.mealsFor(start).map((m) => m.id), ['always']);
      expect(p.nutritionalGoals.energy, 2500);
    });
  });
}
