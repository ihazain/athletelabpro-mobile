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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/visualization_tokens.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/core/widgets/rolling_number.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/journal/models/athlete_status.dart';
import 'package:wger/features/journal/models/journal_entry.dart';
import 'package:wger/features/journal/providers/journal_repository.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// Studies the status rests on (authors and year, title, journal), shown with the method
const statusReferences = [
  (
    'Hooper SL, Mackinnon LT (1995)',
    'Monitoring overtraining in athletes',
    'Sports Medicine 20(5), 321-327',
  ),
  (
    'McLean BD, Coutts AJ, Kelly V, McGuigan MR, Cormack SJ (2010)',
    'Neuromuscular, endocrine, and perceptual fatigue responses during different length '
        'between-match microcycles in professional rugby league players',
    'IJSPP 5(3), 367-383',
  ),
  (
    'Gastin PB, Meyer D, Robinson D (2013)',
    'Perceptions of wellness to monitor adaptive responses to training and competition '
        'in elite Australian football',
    'J Strength Cond Res 27(9), 2518-2526',
  ),
  (
    'Saw AE, Main LC, Gastin PB (2016)',
    'Monitoring the athlete training response: subjective self-reported measures trump '
        'commonly used objective measures',
    'Br J Sports Med 50(5), 281-291',
  ),
  (
    'Impellizzeri FM, Tenan MS, Kempton T, Novak A, Coutts AJ (2020)',
    'Acute:chronic workload ratio: conceptual issues and fundamental pitfalls',
    'IJSPP 15(6), 907-913',
  ),
];

const _levelColors = {
  StatusLevel.baseline: Color(0xff71717a),
  StatusLevel.ready: VizColors.ready,
  StatusLevel.watch: VizColors.takeCare,
  StatusLevel.recover: VizColors.low,
};

/// The athlete's status on the home screen: wellness from the journal against the own
/// normal, and the training of the week against the usual one
class DashboardStatusWidget extends ConsumerWidget {
  /// For tests: the day that counts as today
  final DateTime? today;

  const DashboardStatusWidget({this.today, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final zone = ref.watch(userProfileProvider).value?.timeZone;
    final entries = ref.watch(journalEntriesProvider).value ?? const <JournalEntry>[];
    final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];
    final status = AthleteStatus.of(
      entries: entries,
      sets: [for (final s in sessions) (s.localDayIn(zone), s.logs.length)],
      today: today ?? DateTime.now(),
    );
    final color = _levelColors[status.level]!;
    final label = switch (status.level) {
      StatusLevel.baseline => i18n.statusBaseline,
      StatusLevel.ready => i18n.statusReady,
      StatusLevel.watch => i18n.statusWatch,
      StatusLevel.recover => i18n.statusRecover,
    };
    // Last night's sleep from today's check-in: the hours, otherwise the rating
    final day = today ?? DateTime.now();
    final todayUtc = DateTime.utc(day.year, day.month, day.day);
    final checkIn = entries.where((e) => e.date == todayUtc).firstOrNull;
    final (sleepValue, sleepUnit) = checkIn?.sleepHours != null
        ? (_hours(checkIn!.sleepHours!), ' h')
        : checkIn?.sleep != null
        ? ('${checkIn!.sleep}', '/${JournalEntry.scaleMax}')
        : ('–', '');

    String signed(double value, {int digits = 0}) {
      final text = value.abs().toStringAsFixed(digits);
      return value > 0 ? '+$text' : (value < 0 ? '−$text' : '±$text');
    }

    final scheme = theme.colorScheme;

    // Flat on the page under a hairline: the level first, then the two values and the
    // trend of four weeks
    // Flat on the page: the title, the level as a sentence, the values below it, then the trend of
    // four weeks in full width
    return Padding(
      key: const ValueKey('dashboard-status'),
      padding: const EdgeInsets.fromLTRB(agendaInset, 6, agendaInset, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            i18n.athleteStatus.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            key: ValueKey('status-level-${status.level.name}'),
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 8)],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _Metric(
                    key: const ValueKey('status-wellness'),
                    label: i18n.statusWellness,
                    value: status.recent == null ? '–' : status.recent!.round().toString(),
                    unit: '/100',
                    note: status.wellnessChange == null ? null : signed(status.wellnessChange!),
                    trend: status.wellnessChange,
                  ),
                ),
                VerticalDivider(width: 24, color: scheme.outlineVariant),
                Expanded(
                  child: _Metric(
                    key: const ValueKey('status-load'),
                    label: i18n.statusLoad,
                    value: '${status.setsRecent}',
                    unit: '',
                    note: status.loadChange == null
                        ? null
                        : '${signed(status.loadChange! * 100)} %',
                  ),
                ),
                VerticalDivider(width: 24, color: scheme.outlineVariant),
                Expanded(
                  child: _Metric(
                    key: const ValueKey('status-sleep'),
                    label: i18n.journalSleep,
                    value: sleepValue,
                    unit: sleepUnit,
                  ),
                ),
              ],
            ),
          ),
          // Without a wellness value yet the chart would be empty, so it stays away
          if (status.days.any((day) => day.wellness != null)) ...[
            const SizedBox(height: 8),
            SizedBox(
              key: const ValueKey('status-chart'),
              height: 56,
              child: _StatusChart(status: status),
            ),
          ],
        ],
      ),
    );
  }

  static String _hours(double hours) =>
      hours == hours.roundToDouble() ? hours.round().toString() : hours.toStringAsFixed(1);
}

/// How the athlete status is worked out, with the studies; opened from About us & Support
void showStatusMethod(BuildContext context) {
  final i18n = AppLocalizations.of(context);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            key: const ValueKey('status-method-sheet'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(i18n.statusMethod, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(i18n.statusMethodText, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 8),
              Text(
                i18n.statusChartHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              // What each level means
              for (final (level, label, help) in [
                (StatusLevel.baseline, i18n.statusBaseline, i18n.statusBaselineHelp),
                (StatusLevel.ready, i18n.statusReady, i18n.statusReadyHelp),
                (StatusLevel.watch, i18n.statusWatch, i18n.statusWatchHelp),
                (StatusLevel.recover, i18n.statusRecover, i18n.statusRecoverHelp),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: _levelColors[level],
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(help, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Text(i18n.statusReferences, style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              for (final (authors, title, source) in statusReferences)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('$authors. $title. $source.', style: theme.textTheme.bodySmall),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// One value in a tile; [trend] colours the change (up good, down a warning)
class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final String? note;
  final double? trend;

  const _Metric({
    required this.label,
    required this.value,
    required this.unit,
    this.note,
    this.trend,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final trendColor = trend == null || trend == 0
        ? muted
        : (trend! > 0 ? _levelColors[StatusLevel.ready]! : _levelColors[StatusLevel.watch]!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(color: muted),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            RollingNumber(
              value,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: unit,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    if (note != null)
                      TextSpan(
                        text: ' ${note!}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: trendColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Wellness per day over the last 4 weeks, with the own normal as a band
class _StatusChart extends StatelessWidget {
  final AthleteStatus status;

  const _StatusChart({required this.status});

  @override
  Widget build(BuildContext context) {
    final line = VizColors.categorical.first;
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    final baseline = status.baseline;
    final spread = status.spread;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (AthleteStatus.shown - 1).toDouble(),
        minY: 0,
        maxY: 100,
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(
          topTitles: hidden,
          rightTitles: hidden,
          bottomTitles: hidden,
          leftTitles: hidden,
        ),
        rangeAnnotations: RangeAnnotations(
          horizontalRangeAnnotations: [
            if (baseline != null && spread != null)
              HorizontalRangeAnnotation(
                y1: max(0, baseline - spread),
                y2: min(100, baseline + spread),
                color: VizColors.ready.withValues(alpha: VizStroke.areaOpacity),
              ),
          ],
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (final (index, day) in status.days.indexed)
                if (day.wellness != null) FlSpot(index.toDouble(), day.wellness!),
            ],
            color: line,
            barWidth: VizStroke.primary,
            isCurved: true,
            preventCurveOverShooting: true,
            dotData: FlDotData(
              getDotPainter: (spot, percent, bar, index) =>
                  FlDotCirclePainter(radius: 2, color: line, strokeWidth: 0),
            ),
          ),
        ],
      ),
    );
  }
}
