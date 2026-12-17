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

import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/share_toggle.dart';
import 'package:wger/core/widgets/craft_button.dart';
import 'package:wger/features/journal/models/meal_note.dart';
import 'package:wger/features/journal/providers/meal_repository.dart';
import 'package:wger/features/journal/screens/journal_screen.dart';
import 'package:wger/features/nutrition/models/nutritional_plan.dart';
import 'package:wger/features/nutrition/providers/nutrition_notifier.dart';
import 'package:wger/features/nutrition/screens/nutritional_plan_screen.dart';
import 'package:wger/features/nutrition/widgets/charts.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// Name of a meal of the rough log
String mealLabel(AppLocalizations i18n, String meal) => switch (meal) {
  'breakfast' => i18n.mealBreakfast,
  'lunch' => i18n.mealLunch,
  'dinner' => i18n.mealDinner,
  _ => i18n.mealSnack,
};

String mealSizeLabel(AppLocalizations i18n, String size) => switch (size) {
  'small' => i18n.mealSizeSmall,
  'large' => i18n.mealSizeLarge,
  _ => i18n.mealSizeNormal,
};

IconData mealIcon(String meal) => switch (meal) {
  'breakfast' => Icons.free_breakfast_outlined,
  'lunch' => Icons.lunch_dining_outlined,
  'dinner' => Icons.dinner_dining_outlined,
  _ => Icons.cookie_outlined,
};

/// The top of the Nutrition tab: the running plan with today's values against its goals,
/// and what was eaten today, logged roughly.
class NutritionToday extends ConsumerWidget {
  /// For tests: the day that counts as today
  final DateTime? today;

  const NutritionToday({this.today, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final plan = ref.watch(nutritionProvider).value?.currentPlan;
    final day = journalToday(today);
    final meals = ref.watch(mealsOfDayProvider(day)).value ?? const <MealNote>[];
    final caloriesToday = meals.fold<int>(0, (sum, meal) => sum + (meal.calories ?? 0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plan != null) _PlanCard(plan: plan),
        Card(
          key: const ValueKey('nutrition-meals-today'),
          margin: const EdgeInsets.fromLTRB(10, 6, 10, 6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        i18n.mealsToday,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (caloriesToday > 0)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          i18n.mealCaloriesValue(caloriesToday),
                          key: const ValueKey('meal-calories-today'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                Text(
                  i18n.mealsTodayHelp,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                for (final meal
                    in [...meals]..sort(
                      (a, b) =>
                          MealNote.meals.indexOf(a.meal).compareTo(MealNote.meals.indexOf(b.meal)),
                    ))
                  ListTile(
                    key: ValueKey('meal-${meal.id}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(mealIcon(meal.meal)),
                    title: Text(meal.text.isEmpty ? mealLabel(i18n, meal.meal) : meal.text),
                    subtitle: Text(
                      '${mealLabel(i18n, meal.meal)} · ${mealSizeLabel(i18n, meal.size)}'
                      '${meal.calories != null ? ' · ${i18n.mealCaloriesValue(meal.calories!)}' : ''}'
                      '${meal.shared ? ' · ${i18n.mealShared}' : ''}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: i18n.delete,
                      onPressed: () => ref.read(mealRepositoryProvider).delete(meal.id!),
                    ),
                  ),
              ],
            ),
          ),
        ),
        _CaloriesCard(day: day),
      ],
    );
  }
}

/// Opens the form for a rough meal of [day]
Future<void> showMealSheet(BuildContext context, DateTime day) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => MealNoteSheet(day: day),
);

/// The button of the Nutrition tab, centred above the navigation bar, like the start of
/// the workout player
class LogMealButton extends StatelessWidget {
  /// For tests: the day that counts as today
  final DateTime? today;

  const LogMealButton({this.today, super.key});

  @override
  Widget build(BuildContext context) {
    return CraftButton(
      key: const ValueKey('meal-add'),
      // The craft badge sizes the icon, like on every other craft button
      icon: const Icon(Icons.restaurant),
      label: Text(AppLocalizations.of(context).mealAdd),
      onPressed: () => showMealSheet(context, journalToday(today)),
    );
  }
}

/// The calorie estimates added up per day, for the 7 days up to [day]
List<(DateTime, int)> caloriesPerDay(List<MealNote> meals, DateTime day) {
  final days = [for (var i = 6; i >= 0; i--) DateTime.utc(day.year, day.month, day.day - i)];
  return [
    for (final date in days)
      (
        date,
        meals
            .where((meal) => meal.date == date)
            .fold<int>(0, (sum, meal) => sum + (meal.calories ?? 0)),
      ),
  ];
}

/// The rough calories of the last 7 days as bars, today's bar in full colour
class _CaloriesCard extends ConsumerWidget {
  final DateTime day;

  const _CaloriesCard({required this.day});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final meals = ref.watch(mealsOfWeekProvider(day)).value ?? const <MealNote>[];
    final perDay = caloriesPerDay(meals, day);
    final highest = perDay.fold<int>(0, (top, entry) => max(top, entry.$2));

    return Card(
      key: const ValueKey('nutrition-calories'),
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              i18n.mealCaloriesWeek,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (highest == 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  i18n.mealCaloriesHelp,
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              )
            else ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 140,
                child: BarChart(
                  BarChartData(
                    maxY: highest * 1.25,
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(show: false),
                    barTouchData: const BarTouchData(enabled: false),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      topTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 20,
                          getTitlesWidget: (value, meta) {
                            final calories = perDay[value.toInt()].$2;
                            return Text(
                              calories == 0 ? '' : '$calories',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 22,
                          getTitlesWidget: (value, meta) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              DateFormat.E(locale).format(perDay[value.toInt()].$1),
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        ),
                      ),
                    ),
                    barGroups: [
                      for (final (index, (_, calories)) in perDay.indexed)
                        BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: calories.toDouble(),
                              width: 18,
                              color: index == perDay.length - 1
                                  ? scheme.primary
                                  : scheme.primary.withValues(alpha: 0.45),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The running plan: its name and today's logged values against its goals
class _PlanCard extends StatelessWidget {
  final NutritionalPlan plan;

  const _PlanCard({required this.plan});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final today = plan.loggedNutritionalValuesToday;

    return Card(
      key: const ValueKey('nutrition-current-plan'),
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () =>
            Navigator.of(context).pushNamed(NutritionalPlanScreen.routeName, arguments: plan.id),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                i18n.nutritionCurrentPlan,
                style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary),
              ),
              Text(
                plan.getLabel(context),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Stat(i18n.energy, '${today.energy.round()}', i18n.kcal),
                  _Stat(i18n.protein, '${today.protein.round()}', i18n.g),
                  _Stat(i18n.carbohydrates, '${today.carbohydrates.round()}', i18n.g),
                  _Stat(i18n.fat, '${today.fat.round()}', i18n.g),
                ],
              ),
              if (plan.hasAnyGoals) ...[
                const SizedBox(height: 12),
                FlNutritionalPlanGoalWidget(nutritionalPlan: plan),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String unit;

  const _Stat(this.label, this.value, this.unit);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          '$value $unit',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Logging a meal roughly: which meal, a few words, how big, shared or not
class MealNoteSheet extends ConsumerStatefulWidget {
  final DateTime day;

  const MealNoteSheet({required this.day, super.key});

  @override
  ConsumerState<MealNoteSheet> createState() => _MealNoteSheetState();
}

class _MealNoteSheetState extends ConsumerState<MealNoteSheet> {
  final _text = TextEditingController();
  final _calories = TextEditingController();
  late String _meal = _mealOfNow();
  String _size = 'normal';
  bool _shared = false;

  /// The meal of the time of day: breakfast in the morning, then lunch, dinner, else snack
  static String _mealOfNow() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 11) {
      return 'breakfast';
    }
    if (hour >= 11 && hour < 15) {
      return 'lunch';
    }
    if (hour >= 17 && hour < 22) {
      return 'dinner';
    }
    return 'snack';
  }

  /// The estimate typed in, null when empty or zero, at most the server's bound
  int? get _caloriesValue {
    final value = int.tryParse(_calories.text);
    return value == null || value <= 0 ? null : min(value, MealNote.caloriesMax);
  }

  @override
  void dispose() {
    _text.dispose();
    _calories.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(i18n.mealAdd, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [
              for (final meal in MealNote.meals)
                ChoiceChip(
                  key: ValueKey('meal-kind-$meal'),
                  avatar: Icon(mealIcon(meal), size: 18),
                  label: Text(mealLabel(i18n, meal)),
                  selected: _meal == meal,
                  onSelected: (_) => setState(() => _meal = meal),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('meal-text'),
            controller: _text,
            maxLength: MealNote.textMax,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: i18n.mealTextHint),
          ),
          TextField(
            key: const ValueKey('meal-calories'),
            controller: _calories,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: InputDecoration(
              labelText: i18n.mealCalories,
              suffixText: i18n.kcal,
              prefixIcon: const Icon(Icons.local_fire_department_outlined),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              for (final size in MealNote.sizes)
                ButtonSegment(value: size, label: Text(mealSizeLabel(i18n, size))),
            ],
            selected: {_size},
            onSelectionChanged: (sizes) => setState(() => _size = sizes.first),
          ),
          const SizedBox(height: 12),
          ShareToggle(
            key: const ValueKey('meal-share'),
            label: i18n.journalShareWithCoach,
            value: _shared,
            onChanged: (value) => setState(() => _shared = value),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey('meal-save'),
            onPressed: () async {
              await ref
                  .read(mealRepositoryProvider)
                  .add(
                    MealNote(
                      date: widget.day,
                      meal: _meal,
                      text: _text.text.trim(),
                      size: _size,
                      calories: _caloriesValue,
                      shared: _shared,
                    ),
                  );
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
            child: Text(i18n.save),
          ),
        ],
      ),
    );
  }
}
