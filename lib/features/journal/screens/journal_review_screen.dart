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

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/wide_screen_wrapper.dart';
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/features/journal/models/journal_entry.dart';
import 'package:wger/features/journal/models/journal_review.dart';
import 'package:wger/features/journal/providers/journal_repository.dart';
import 'package:wger/features/journal/screens/journal_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// Weekly, monthly and yearly review of the journal: how many days were written, the
/// average of each rating with the change to the period before, and their course.
class JournalReviewScreen extends ConsumerStatefulWidget {
  /// For tests: the day that counts as today
  final DateTime? today;

  const JournalReviewScreen({this.today, super.key});

  @override
  ConsumerState<JournalReviewScreen> createState() => _JournalReviewScreenState();
}

class _JournalReviewScreenState extends ConsumerState<JournalReviewScreen> {
  late final DateTime _today = widget.today ?? journalToday();
  late JournalPeriod _period = JournalPeriod.of(JournalReviewKind.week, _today);

  String _label(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    switch (_period.kind) {
      case JournalReviewKind.week:
        return '${DateFormat.MMMd(locale).format(_period.start)} – '
            '${DateFormat.yMMMd(locale).format(_period.end)}';
      case JournalReviewKind.month:
        return DateFormat.yMMMM(locale).format(_period.start);
      case JournalReviewKind.year:
        return DateFormat.y(locale).format(_period.start);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final entries = ref.watch(journalEntriesProvider).value ?? const <JournalEntry>[];
    final review = JournalReview.of(entries, _period, _today);
    final before = JournalReview.of(entries, _period.previous, _today);
    final ratings = journalRatings(i18n);
    final isCurrent = _period.contains(_today);

    return Scaffold(
      appBar: AppBar(title: Text(i18n.journalReview)),
      body: WidescreenWrapper(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(
              child: PillSegments<JournalReviewKind>(
                values: JournalReviewKind.values,
                selected: _period.kind,
                onChanged: (kind) => setState(() => _period = JournalPeriod.of(kind, _today)),
                minSegmentWidth: 76,
                segment: (kind) => PillSegment(switch (kind) {
                  JournalReviewKind.week => i18n.journalWeek,
                  JournalReviewKind.month => i18n.journalMonth,
                  JournalReviewKind.year => i18n.journalYear,
                }),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  key: const ValueKey('journal-review-previous'),
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() => _period = _period.previous),
                ),
                Expanded(
                  child: Text(
                    _label(context),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  key: const ValueKey('journal-review-next'),
                  icon: const Icon(Icons.chevron_right),
                  onPressed: isCurrent ? null : () => setState(() => _period = _period.next),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              i18n.journalDaysWritten(review.written, review.days),
              key: const ValueKey('journal-review-written'),
              style: theme.textTheme.bodyLarge,
            ),
            if (review.days > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: review.written / review.days,
                    minHeight: 7,
                  ),
                ),
              ),
            if (review.averages.every((value) => value == null))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  i18n.journalNoRatings,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else ...[
              Text(i18n.journalAverages, style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              for (var i = 0; i < ratings.length; i++)
                if (review.averages[i] != null)
                  Row(
                    children: [
                      Expanded(
                        child: JournalRatingBar(
                          label: ratings[i].$1,
                          color: ratings[i].$2,
                          value: review.averages[i]!,
                        ),
                      ),
                      SizedBox(
                        width: 56,
                        child: _Change(
                          now: review.averages[i]!,
                          before: before.averages[i],
                          // Less soreness and stress are the better direction
                          lowerIsBetter: journalLowerIsBetter.contains(i),
                        ),
                      ),
                    ],
                  ),
              const SizedBox(height: 4),
              Text(
                i18n.journalComparedToPrevious,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 200,
                child: _Course(review: review, ratings: ratings),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The change of an average to the period before, coloured by whether it is better
class _Change extends StatelessWidget {
  final double now;
  final double? before;
  final bool lowerIsBetter;

  const _Change({required this.now, required this.before, required this.lowerIsBetter});

  @override
  Widget build(BuildContext context) {
    final previous = before;
    if (previous == null) {
      return const SizedBox.shrink();
    }
    final delta = now - previous;
    if (delta.abs() < 0.05) {
      return Text('±0', textAlign: TextAlign.end, style: Theme.of(context).textTheme.bodySmall);
    }
    final better = lowerIsBetter ? delta < 0 : delta > 0;
    return Text(
      '${delta > 0 ? '+' : '−'}${delta.abs().toStringAsFixed(1)}',
      textAlign: TextAlign.end,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: better ? const Color(0xff22a06b) : const Color(0xffe5484d),
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// The ratings over the period: per day (week, month) or per month (year)
class _Course extends StatelessWidget {
  final JournalReview review;
  final List<(String, Color, int? Function(JournalEntry))> ratings;

  const _Course({required this.review, required this.ratings});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final period = review.period;
    final last = period.kind == JournalReviewKind.year
        ? 11
        : period.end.difference(period.start).inDays;
    final locale = Localizations.localeOf(context).toString();
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: last.toDouble(),
        minY: 1,
        maxY: JournalEntry.scaleMax.toDouble(),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (_) => FlLine(color: scheme.outlineVariant, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: hidden,
          rightTitles: hidden,
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, interval: 1, reservedSize: 22),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: period.kind == JournalReviewKind.month ? 7 : 1,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                final label = switch (period.kind) {
                  JournalReviewKind.week => DateFormat.E(
                    locale,
                  ).format(period.start.add(Duration(days: index))),
                  JournalReviewKind.month => '${index + 1}',
                  JournalReviewKind.year => DateFormat(
                    'MMMMM',
                    locale,
                  ).format(DateTime.utc(period.start.year, index + 1)),
                };
                return Text(label, style: Theme.of(context).textTheme.bodySmall);
              },
            ),
          ),
        ),
        lineBarsData: [
          for (var i = 0; i < ratings.length; i++)
            LineChartBarData(
              spots: [
                for (final (index, values) in review.points)
                  if (values[i] != null) FlSpot(index.toDouble(), values[i]!),
              ],
              color: ratings[i].$2,
              barWidth: 2.5,
              isCurved: true,
              preventCurveOverShooting: true,
              dotData: const FlDotData(show: true),
            ),
        ],
      ),
    );
  }
}
