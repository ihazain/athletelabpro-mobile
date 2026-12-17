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
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/visualization_tokens.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/core/widgets/rolling_number.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/journal/models/meal_note.dart';
import 'package:wger/features/journal/providers/meal_repository.dart';
import 'package:wger/features/journal/screens/journal_screen.dart';
import 'package:wger/features/nutrition/providers/hydration.dart';
import 'package:wger/features/nutrition/providers/nutrition_notifier.dart';
import 'package:wger/features/nutrition/widgets/drink_sheet.dart';
import 'package:wger/features/routines/models/day_data.dart';
import 'package:wger/features/routines/models/exercise_progress.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/routines_notifier.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// Today in three rings, like on a watch: calories eaten, fluid drunk, sessions of the week.
/// Each ring fills towards today's goal; tapping the fluid ring logs a drink.
class DailyRings extends ConsumerWidget {
  const DailyRings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final zone = ref.watch(userProfileProvider).value?.timeZone;
    final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];
    final targets = ref.watch(todayTargetsProvider);

    // Eaten: the plan's diary or the rough meals, whichever says more
    final logged = ref.watch(nutritionProvider).value?.currentPlan?.loggedNutritionalValuesToday;
    final meals = ref.watch(mealsOfDayProvider(journalToday())).value ?? const <MealNote>[];
    final mealKcal = meals.fold<int>(0, (sum, meal) => sum + (meal.calories ?? 0));
    final kcal = [logged?.energy.round() ?? 0, mealKcal].reduce((a, b) => a > b ? a : b);
    final drunk = ref.watch(drunkOnProvider(today)).value ?? 0;

    // The week's sessions against the plan's days, without a plan the usual week
    final routine = ref.watch(routinesRiverpodProvider).value?.currentRoutine;
    final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    final planned = [
      for (var i = 0; i < 7; i++)
        if (plannedOn(
          DateTime(monday.year, monday.month, monday.day + i),
          routine?.dayData ?? const <DayData>[],
        ).isNotEmpty)
          i,
    ].length;
    final lastMonth = TrainingSummary.of(sessions, zone, now, weeks: 4).sessions;
    final weekGoal = planned > 0 ? planned : (lastMonth / 4).ceil().clamp(1, 7);
    final weekDone = trainedThisWeek(sessions, zone, now);

    return Padding(
      key: const ValueKey('daily-rings'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: _Ring(
              key: const ValueKey('ring-calories'),
              value: '$kcal',
              goal: '/ ${targets.kcal}',
              label: i18n.ringCalories,
              share: kcal / targets.kcal,
              color: VizColors.categorical[3],
            ),
          ),
          Expanded(
            child: _Ring(
              key: const ValueKey('ring-hydration'),
              value: drinkLabel(drunk),
              goal: '/ ${drinkLabel(targets.fluid)}',
              label: i18n.ringHydration,
              share: drunk / targets.fluid,
              color: VizColors.categorical[0],
              onTap: () => showDrinkSheet(context),
            ),
          ),
          Expanded(
            child: _Ring(
              key: const ValueKey('ring-training'),
              value: '$weekDone',
              goal: i18n.progressOfGoal(weekGoal),
              label: i18n.ringTraining,
              share: weekDone / weekGoal,
              color: weekDone >= weekGoal ? VizColors.ready : VizColors.categorical[1],
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  final String value;
  final String goal;
  final String label;
  final double share;
  final Color color;
  final VoidCallback? onTap;

  const _Ring({
    required this.value,
    required this.goal,
    required this.label,
    required this.share,
    required this.color,
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return InkResponse(
      onTap: onTap,
      radius: 56,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.maxWidth.clamp(0, 70).toDouble();
          return Column(
            children: [
              SizedBox.square(
                dimension: size,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: share.clamp(0.0, 1.0)),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (context, fill, _) => CircularProgressIndicator(
                        value: fill,
                        strokeWidth: size / 11,
                        strokeCap: StrokeCap.round,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.15),
                      ),
                    ),
                    Center(
                      child: Padding(
                        padding: EdgeInsets.all(size / 8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              RollingNumber(
                                value,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.1,
                                ),
                              ),
                              Text(goal, style: theme.textTheme.labelSmall?.copyWith(color: muted)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          );
        },
      ),
    );
  }
}
