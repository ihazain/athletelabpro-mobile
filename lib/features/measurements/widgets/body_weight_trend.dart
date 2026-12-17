/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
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
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/visualization_tokens.dart';
import 'package:wger/features/measurements/charts/range.dart';
import 'package:wger/features/measurements/charts/series.dart';
import 'package:wger/features/measurements/models/measurement_category.dart';
import 'package:wger/features/measurements/widgets/helpers.dart';

/// The points of [points] inside [range], oldest first
List<MeasurementChartEntry> weightPointsIn(List<MeasurementChartEntry> points, ChartRange range) {
  final cutoff = range.cutoff;
  return [
    for (final point in points)
      if (cutoff == null || !point.date.isBefore(cutoff)) point,
  ]..sort((a, b) => a.date.compareTo(b.date));
}

/// The value axis: at least [minSpan] high around the values, on steps of [step]
({double min, double max, double step}) weightAxis(Iterable<num> values, {double minSpan = 2}) {
  final low = values.map((v) => v.toDouble()).reduce(min);
  final high = values.map((v) => v.toDouble()).reduce(max);
  final span = max(minSpan, high - low);
  final step = span <= 2
      ? 0.5
      : span <= 5
      ? 1.0
      : span <= 12
      ? 2.0
      : 5.0;
  final middle = (low + high) / 2;
  var bottom = ((middle - span / 2) / step).floorToDouble() * step;
  var top = ((middle + span / 2) / step).ceilToDouble() * step;
  if (top - bottom < minSpan) {
    top = bottom + minSpan;
  }
  bottom = min(bottom, (low / step).floorToDouble() * step);
  top = max(top, (high / step).ceilToDouble() * step);
  return (min: bottom, max: top, step: step);
}

/// Body weight over the chosen range, flat on the page: the change as a big number, a
/// smooth line with a soft area under it, the newest value marked. Touching the line
/// shows value and day.
class BodyWeightTrend extends ConsumerWidget {
  final MeasurementCategory category;
  final ChartRange range;

  /// Unit the values are converted to and its label (kg reads كغم in Arabic)
  final String unit;
  final String unitLabel;

  const BodyWeightTrend({
    required this.category,
    required this.range,
    required this.unit,
    required this.unitLabel,
    super.key,
  });

  static const double chartHeight = 170;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MeasurementChartArea<List<MeasurementChartEntry>>(
      key: const ValueKey('body-weight-trend'),
      identity: category.id!,
      watch: (ref) => chartPointsFor(ref, category, range, targetUnit: unit),
      loading: const SizedBox(height: chartHeight + 56),
      onError: (_, _) => [const SizedBox(height: chartHeight + 56)],
      builder: (context, all) => [_build(context, weightPointsIn(all, range))],
    );
  }

  Widget _build(BuildContext context, List<MeasurementChartEntry> points) {
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final locale = Localizations.localeOf(context).toString();
    final number = NumberFormat('0.0', locale);
    final line = VizColors.categorical.first;

    final first = points.first;
    final last = points.last;
    final change = last.value - first.value;
    final changeText = change.abs() < 0.05
        ? '±${number.format(0)}'
        : '${change > 0 ? '+' : '−'}${number.format(change.abs())}';
    final axis = weightAxis(points.map((p) => p.value), minSpan: unit == 'lb' ? 4 : 2);
    final start = first.date;
    double x(DateTime date) => date.difference(start).inHours / 24;
    final spots = [for (final p in points) FlSpot(x(p.date), p.value.toDouble())];
    final maxX = max(1.0, spots.last.x);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The change over the range leads; low and high of the range beside it
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                changeText,
                key: const ValueKey('body-weight-change'),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              Text(unitLabel, style: theme.textTheme.titleSmall?.copyWith(color: muted)),
              const Spacer(),
              if (points.length > 1)
                Text(
                  '${number.format(points.map((p) => p.value).reduce(min))} – '
                  '${number.format(points.map((p) => p.value).reduce(max))}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: chartHeight,
            child: LineChart(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              LineChartData(
                minX: 0,
                maxX: maxX,
                minY: axis.min,
                maxY: axis.max,
                borderData: FlBorderData(show: false),
                clipData: const FlClipData.all(),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: axis.step,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                    strokeWidth: VizStroke.grid,
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  leftTitles: const AxisTitles(),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      interval: axis.step,
                      getTitlesWidget: (value, meta) =>
                          value == meta.min || value == meta.max && axis.max - axis.min > axis.step
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                NumberFormat(axis.step < 1 ? '0.0' : '0', locale).format(value),
                                style: theme.textTheme.labelSmall?.copyWith(color: muted),
                              ),
                            ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      interval: maxX,
                      getTitlesWidget: (value, meta) {
                        final date = start.add(Duration(hours: (value * 24).round()));
                        // The first and last date stay inside the chart's width
                        return SideTitleWidget(
                          meta: meta,
                          space: 6,
                          fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                          child: Text(
                            DateFormat.MMMd(locale).format(date.toLocal()),
                            style: theme.textTheme.labelSmall?.copyWith(color: muted),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => scheme.inverseSurface,
                    getTooltipItems: (touched) => [
                      for (final spot in touched)
                        LineTooltipItem(
                          '${number.format(spot.y)} $unitLabel\n',
                          TextStyle(
                            color: scheme.onInverseSurface,
                            fontWeight: FontWeight.w700,
                          ),
                          children: [
                            TextSpan(
                              text: DateFormat.MMMd(
                                locale,
                              ).format(points[spot.spotIndex].date.toLocal()),
                              style: TextStyle(
                                color: scheme.onInverseSurface.withValues(alpha: 0.7),
                                fontWeight: FontWeight.w400,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    color: line,
                    barWidth: VizStroke.primary,
                    isCurved: spots.length > 2,
                    preventCurveOverShooting: true,
                    isStrokeCapRound: true,
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [line.withValues(alpha: 0.28), line.withValues(alpha: 0)],
                      ),
                    ),
                    // Only the newest value gets a mark, with a halo
                    dotData: FlDotData(
                      checkToShowDot: (spot, bar) => spot == bar.spots.last,
                      getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                        radius: 5,
                        color: line,
                        strokeWidth: 3,
                        strokeColor: theme.scaffoldBackgroundColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
