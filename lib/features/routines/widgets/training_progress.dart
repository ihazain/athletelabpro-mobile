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
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/consts.dart';
import 'package:wger/core/visualization_tokens.dart';
import 'package:wger/core/widgets/dashboard/week_goal.dart';
import 'package:wger/core/widgets/rolling_number.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/exercises/providers/exercises_notifier.dart';
import 'package:wger/features/routines/models/exercise_progress.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// Weeks of the summary at the top and of the exercises' development
const progressSummaryWeeks = 4;
const progressExerciseWeeks = 12;

/// How the training develops, as pictures: the week against its goal, the sets per week of
/// the last three months, the best gain large and every exercise as a small chart
class TrainingProgressView extends ConsumerWidget {
  final DateTime? today;

  const TrainingProgressView({this.today, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final now = today ?? DateTime.now();
    final zone = ref.watch(userProfileProvider).value?.timeZone;
    final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];
    final summary = TrainingSummary.of(sessions, zone, now, weeks: progressSummaryWeeks);
    final weekly = weeklyTraining(sessions, zone, now, weeks: progressExerciseWeeks);
    final exercises = exerciseProgress(sessions, zone, now, weeks: progressExerciseWeeks);
    // The biggest gain first: what went well leads
    final ranked = [...exercises]..sort((a, b) => (b.change ?? -1e9).compareTo(a.change ?? -1e9));
    final lead = ranked.isNotEmpty && (ranked.first.change ?? 0) > 0 ? ranked.first : null;
    final rest = lead == null ? ranked : ranked.skip(1).toList();

    return ListView(
      key: const ValueKey('training-progress'),
      padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
      children: [
        TrainingWeekGoal(today: today),
        const SizedBox(height: 28),
        _Label(i18n.progressLastWeeks(progressSummaryWeeks)),
        Row(
          children: [
            Expanded(
              child: _Figure(
                key: const ValueKey('progress-sessions'),
                label: i18n.progressSessions,
                value: summary.sessions,
                before: summary.sessionsBefore,
              ),
            ),
            Expanded(
              child: _Figure(
                key: const ValueKey('progress-sets'),
                label: i18n.sets,
                value: summary.sets,
                before: summary.setsBefore,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          key: const ValueKey('progress-weekly'),
          height: 96,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (context, grow, _) => CustomPaint(
              size: Size.infinite,
              painter: _WeeklyBars(
                [for (final (_, _, sets) in weekly) sets],
                recent: progressSummaryWeeks,
                grow: grow,
                color: VizColors.categorical.first,
                faded: theme.colorScheme.onSurface.withValues(alpha: 0.12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        _Label(i18n.exercises),
        const SizedBox(height: 4),
        if (exercises.isEmpty)
          Text(
            i18n.progressNoExercises,
            key: const ValueKey('progress-no-exercises'),
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
        if (lead != null) _LeadExercise(lead),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 20.0;
            final width = (constraints.maxWidth - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: 22,
              children: [
                for (final progress in rest) SizedBox(width: width, child: _ExerciseCell(progress)),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

/// A count with its change against the same span before
class _Figure extends StatelessWidget {
  final String label;
  final int value;
  final int before;

  const _Figure({required this.label, required this.value, required this.before, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final change = value - before;
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            RollingNumber(
              '$value',
              style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 8),
            Text(
              change > 0 ? '+$change' : (change < 0 ? '−${-change}' : '±0'),
              style: theme.textTheme.labelLarge?.copyWith(
                color: change > 0 ? VizColors.ready : (change < 0 ? VizColors.takeCare : muted),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
      ],
    );
  }
}

/// Sets per week as bars, the last [recent] weeks in colour, the newest marked
class _WeeklyBars extends CustomPainter {
  final List<int> sets;
  final int recent;
  final double grow;
  final Color color;
  final Color faded;

  const _WeeklyBars(
    this.sets, {
    required this.recent,
    required this.grow,
    required this.color,
    required this.faded,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (sets.isEmpty) {
      return;
    }
    final most = sets.reduce((a, b) => a > b ? a : b);
    const gap = 6.0;
    final width = (size.width - gap * (sets.length - 1)) / sets.length;
    for (var i = 0; i < sets.length; i++) {
      final share = most == 0 ? 0.0 : sets[i] / most;
      // An empty week still shows as a stub, so the weeks read as a row
      final height = (size.height * share * grow).clamp(3.0, size.height);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * (width + gap), size.height - height, width, height),
        Radius.circular(width.clamp(0, 8) / 2),
      );
      canvas.drawRRect(rect, Paint()..color = i >= sets.length - recent ? color : faded);
    }
  }

  @override
  bool shouldRepaint(_WeeklyBars old) =>
      old.sets != sets || old.grow != grow || old.color != color || old.faded != faded;
}

String _changeText(double? change) => change == null
    ? '–'
    : '${change > 0 ? '+' : (change < 0 ? '−' : '±')}${(change.abs() * 100).round()} %';

Color _changeColor(double? change, Color muted) =>
    change == null || change == 0 ? muted : (change > 0 ? VizColors.ready : VizColors.takeCare);

/// The exercise's name and the best set of its last day
(String, String) _nameAndBest(BuildContext context, WidgetRef ref, ExerciseProgress progress) {
  final locale = Localizations.localeOf(context);
  final exercise =
      ref.watch(exercisesProvider).value?.getByIdOrNull(progress.exerciseId) ??
      progress.best.exerciseObjOrNull;
  final best = progress.best;
  final unit = best.weightUnitId == WEIGHT_UNIT_LB ? 'lb' : 'kg';
  final number = NumberFormat('#,##0.##', locale.toString());
  return (
    exercise?.getTranslation(locale.languageCode).name ?? '…',
    [
      '${number.format(best.weight)} $unit × ${number.format(best.repetitions)}',
      DateFormat.MMMd(locale.toLanguageTag()).format(progress.days.last.$1),
    ].join(' · '),
  );
}

/// The best gain: name, change and curve large
class _LeadExercise extends ConsumerWidget {
  final ExerciseProgress progress;

  const _LeadExercise(this.progress);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final (name, detail) = _nameAndBest(context, ref, progress);
    return Padding(
      key: ValueKey('progress-exercise-${progress.exerciseId}'),
      padding: const EdgeInsets.only(top: 6, bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(detail, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                  ],
                ),
              ),
              RollingNumber(
                _changeText(progress.change),
                key: const ValueKey('progress-lead-change'),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: _changeColor(progress.change, muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 72,
            width: double.infinity,
            child: CustomPaint(
              painter: _Sparkline([for (final (_, value) in progress.days) value], fill: true),
            ),
          ),
        ],
      ),
    );
  }
}

/// One exercise as a small chart: the change large, the curve, the name below
class _ExerciseCell extends ConsumerWidget {
  final ExerciseProgress progress;

  const _ExerciseCell(this.progress);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final (name, detail) = _nameAndBest(context, ref, progress);
    return Column(
      key: ValueKey('progress-exercise-${progress.exerciseId}'),
      children: [
        Text(
          _changeText(progress.change),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: _changeColor(progress.change, muted),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 36,
          width: double.infinity,
          child: CustomPaint(
            painter: _Sparkline([for (final (_, value) in progress.days) value], fill: true),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}

/// The values as a line from the first to the last, the last one as a dot
class _Sparkline extends CustomPainter {
  final List<double> values;

  /// A soft area under the line, for the large one
  final bool fill;

  const _Sparkline(this.values, {this.fill = false});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) {
      return;
    }
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final span = high - low;
    Offset at(int index) => Offset(
      values.length == 1 ? size.width : size.width * index / (values.length - 1),
      span == 0
          ? size.height / 2
          : size.height - 2 - (size.height - 4) * (values[index] - low) / span,
    );
    final color = VizColors.categorical.first;
    if (values.length > 1) {
      final path = Path()..moveTo(at(0).dx, at(0).dy);
      for (var i = 1; i < values.length; i++) {
        path.lineTo(at(i).dx, at(i).dy);
      }
      if (fill) {
        final area = Path.from(path)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
            ).createShader(Offset.zero & size),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(at(values.length - 1), 2.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Sparkline oldDelegate) =>
      oldDelegate.values != values || oldDelegate.fill != fill;
}
