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
import 'package:wger/features/routines/models/day_data.dart';
import 'package:wger/features/routines/models/exercise_progress.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/routines_notifier.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// This week's sessions against the goal, the weeks in a row and the new bests. On Home and
/// on top of the training progress.
class TrainingWeekGoal extends ConsumerWidget {
  final DateTime? today;

  /// Smaller, for Home
  final bool compact;

  const TrainingWeekGoal({this.today, this.compact = false, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = today ?? DateTime.now();
    final zone = ref.watch(userProfileProvider).value?.timeZone;
    final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];
    final routine = ref.watch(routinesRiverpodProvider).value?.currentRoutine;
    final day = DateTime(now.year, now.month, now.day);
    final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
    final planned = [
      for (var i = 0; i < 7; i++)
        if (plannedOn(
          DateTime(monday.year, monday.month, monday.day + i),
          routine?.dayData ?? const <DayData>[],
        ).isNotEmpty)
          i,
    ].length;
    // The plan's days are the goal; without a plan the usual week of the last month
    final lastMonth = TrainingSummary.of(sessions, zone, now, weeks: 4).sessions;
    final goal = planned > 0 ? planned : (lastMonth / 4).ceil().clamp(1, 7);

    return _WeekGoalView(
      ring: compact ? 76 : 96,
      done: trainedThisWeek(sessions, zone, now),
      goal: goal,
      streak: weekStreak(sessions, zone, now),
      bests: newBests(exerciseProgress(sessions, zone, now)),
    );
  }
}

/// The week as a goal: a ring of one segment per planned session, filled as they are done,
/// with the number done large inside. Beside it the weeks in a row and the new bests.
class _WeekGoalView extends StatelessWidget {
  final int done;
  final int goal;
  final int streak;
  final int bests;

  /// The ring's diameter
  final double ring;

  const _WeekGoalView({
    required this.ring,
    required this.done,
    required this.goal,
    required this.streak,
    required this.bests,
  });

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final reached = done >= goal;

    final caption = theme.textTheme.bodySmall?.copyWith(color: muted);
    Widget stat(Key key, int value, String label) => Column(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        RollingNumber(
          '$value',
          style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: caption),
      ],
    );

    // Three equal columns, each centred: the ring, the weeks in a row, the new bests
    return Row(
      key: const ValueKey('progress-week-goal'),
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: ring,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: done.toDouble()),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => CustomPaint(
                    painter: _GoalRing(
                      done: value,
                      goal: goal,
                      stroke: ring / 11,
                      color: reached ? VizColors.ready : VizColors.categorical.first,
                      track: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          RollingNumber(
                            '$done',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                          Text(
                            i18n.progressOfGoal(goal),
                            style: theme.textTheme.labelSmall?.copyWith(color: muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(i18n.progressThisWeek, style: caption),
            ],
          ),
        ),
        Expanded(
          child: stat(const ValueKey('progress-streak'), streak, i18n.progressWeekStreak),
        ),
        Expanded(child: stat(const ValueKey('progress-bests'), bests, i18n.progressNewBests)),
      ],
    );
  }
}

class _GoalRing extends CustomPainter {
  final double done;
  final int goal;
  final double stroke;
  final Color color;
  final Color track;

  const _GoalRing({
    required this.done,
    required this.goal,
    required this.stroke,
    required this.color,
    required this.track,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final count = goal.clamp(1, 14);
    // A small gap between the segments, none for a single one
    final gap = count == 1 ? 0.0 : 0.09;
    final sweep = (2 * 3.141592653589793 - gap * count) / count;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final startAngle = -3.141592653589793 / 2 + i * (sweep + gap) + gap / 2;
      canvas.drawArc(rect, startAngle, sweep, false, paint..color = track);
      final filled = (done - i).clamp(0.0, 1.0);
      if (filled > 0) {
        canvas.drawArc(rect, startAngle, sweep * filled, false, paint..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_GoalRing old) =>
      old.done != done || old.goal != goal || old.color != color || old.track != track;
}
