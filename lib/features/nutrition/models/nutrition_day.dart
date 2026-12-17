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

/// A kind of day of a nutrition plan (`nutrition_nutritionday`), e.g. training day or
/// rest day: the weekdays and weeks of the plan it applies on, and its own goals.
///
/// Planned on the web; the app reads it to show the meals and goals of today.
class NutritionDay {
  final String id;
  final String planId;
  final int order;
  final String name;

  /// ISO weekdays (1 Monday to 7 Sunday), comma separated
  final String weekdays;

  /// Weeks of the plan (1 is the week of its start), comma separated; empty is every week
  final String weeks;

  final int? goalEnergy;
  final int? goalProtein;
  final int? goalCarbohydrates;
  final int? goalFat;
  final int? goalFiber;

  const NutritionDay({
    required this.id,
    required this.planId,
    this.order = 1,
    required this.name,
    this.weekdays = '1,2,3,4,5,6,7',
    this.weeks = '',
    this.goalEnergy,
    this.goalProtein,
    this.goalCarbohydrates,
    this.goalFat,
    this.goalFiber,
  });

  static Set<int> _numbers(String value) =>
      value.split(',').map((part) => int.tryParse(part.trim())).whereType<int>().toSet();

  Set<int> get weekdayNumbers => _numbers(weekdays);

  Set<int> get weekNumbers => _numbers(weeks);

  bool applies(int week, int weekday) {
    final weeks = weekNumbers;
    return weekdayNumbers.contains(weekday) && (weeks.isEmpty || weeks.contains(week));
  }

  bool get hasGoals =>
      goalEnergy != null ||
      goalProtein != null ||
      goalCarbohydrates != null ||
      goalFat != null ||
      goalFiber != null;
}
