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

import 'package:wger/features/journal/models/journal_entry.dart';

/// How an athlete is doing, from the journal and the logged training.
///
/// Wellness follows the short 1 to 5 questionnaires of McLean et al. (2010) and Hooper
/// & Mackinnon (1995), answered in the morning: mood, energy, sleep, soreness and
/// stress (the last two reversed), averaged and shown as 0 to 100. The last 7 days are compared with the athlete's own baseline, the 28
/// days before them, as a z-score (Gastin et al. 2013; subjective measures respond to
/// training load, Saw et al. 2016). The training load is the number of logged sets of
/// the last 7 days against the average week of the 4 weeks before. It is shown as
/// information only: ratio thresholds for injury risk are disputed (Impellizzeri et
/// al. 2020), so the status rests on wellness alone.
enum StatusLevel { baseline, ready, watch, recover }

class StatusDay {
  final DateTime day;
  final double? wellness;
  final int sets;

  const StatusDay(this.day, this.wellness, this.sets);
}

class AthleteStatus {
  /// Days shown in the chart and making up the recent period
  static const shown = 28;
  static const recentDays = 7;
  static const baselineDays = 28;

  /// Least data for a meaningful comparison
  static const minBaselineEntries = 7;
  static const minRecentEntries = 3;

  /// Floor of the spread (points of 100): below it a tiny wobble would read as a big
  /// change, about the smallest step of one rating on one day
  static const minSpread = 5.0;

  static const watchZ = -0.5;
  static const recoverZ = -1.0;

  /// The last [shown] days, oldest first
  final List<StatusDay> days;
  final double? recent;
  final double? baseline;
  final double? spread;
  final double? z;
  final int setsRecent;

  /// Average sets of a week in the 4 weeks before the recent one, null without any
  final double? setsUsual;
  final StatusLevel level;

  const AthleteStatus({
    required this.days,
    required this.recent,
    required this.baseline,
    required this.spread,
    required this.z,
    required this.setsRecent,
    required this.setsUsual,
    required this.level,
  });

  /// Change of the recent wellness to the baseline, in points of 100
  double? get wellnessChange => recent != null && baseline != null ? recent! - baseline! : null;

  /// Change of the recent load to the usual week, as a fraction (0.2 = 20 % more)
  double? get loadChange =>
      setsUsual != null && setsUsual! > 0 ? (setsRecent - setsUsual!) / setsUsual! : null;

  /// Wellness of one entry, 0 to 100, null without any rating
  static double? wellnessOf(JournalEntry entry) {
    final items = [
      entry.mood,
      entry.energy,
      entry.sleep,
      if (entry.soreness != null) JournalEntry.scaleMax + 1 - entry.soreness!,
      if (entry.stress != null) JournalEntry.scaleMax + 1 - entry.stress!,
    ].whereType<int>().toList();
    if (items.isEmpty) {
      return null;
    }
    final mean = items.reduce((a, b) => a + b) / items.length;
    return (mean - 1) / (JournalEntry.scaleMax - 1) * 100;
  }

  /// [sets] holds the calendar day and the number of sets of each training session
  factory AthleteStatus.of({
    required List<JournalEntry> entries,
    required List<(DateTime, int)> sets,
    required DateTime today,
  }) {
    final last = DateTime.utc(today.year, today.month, today.day);
    DateTime back(int n) => DateTime.utc(last.year, last.month, last.day - n);

    final byDay = <DateTime, List<double>>{};
    for (final entry in entries) {
      final value = wellnessOf(entry);
      if (value != null) {
        byDay.putIfAbsent(entry.date, () => []).add(value);
      }
    }
    double? wellnessOn(DateTime day) {
      final values = byDay[day];
      return values == null ? null : values.reduce((a, b) => a + b) / values.length;
    }

    final setsByDay = <DateTime, int>{};
    for (final (day, count) in sets) {
      final key = DateTime.utc(day.year, day.month, day.day);
      setsByDay[key] = (setsByDay[key] ?? 0) + count;
    }

    List<double> wellnessBetween(int from, int to) => [
      for (var n = from; n <= to; n++)
        if (wellnessOn(back(n)) != null) wellnessOn(back(n))!,
    ];
    int setsBetween(int from, int to) {
      var total = 0;
      for (var n = from; n <= to; n++) {
        total += setsByDay[back(n)] ?? 0;
      }
      return total;
    }

    final recentValues = wellnessBetween(0, recentDays - 1);
    final baselineValues = wellnessBetween(recentDays, recentDays + baselineDays - 1);
    final recent = recentValues.length >= minRecentEntries ? _mean(recentValues) : null;
    final baseline = baselineValues.length >= minBaselineEntries ? _mean(baselineValues) : null;
    final spread = baseline == null ? null : max(_sd(baselineValues, baseline), minSpread);
    final z = recent != null && baseline != null ? (recent - baseline) / spread! : null;

    final StatusLevel level;
    if (z == null) {
      level = StatusLevel.baseline;
    } else if (z <= recoverZ) {
      level = StatusLevel.recover;
    } else if (z <= watchZ) {
      level = StatusLevel.watch;
    } else {
      level = StatusLevel.ready;
    }

    final earlier = setsBetween(recentDays, recentDays + baselineDays - 1);
    final hasEarlier = setsByDay.keys.any((day) => !day.isAfter(back(recentDays)));
    return AthleteStatus(
      days: [
        for (var n = shown - 1; n >= 0; n--)
          StatusDay(back(n), wellnessOn(back(n)), setsByDay[back(n)] ?? 0),
      ],
      recent: recent,
      baseline: baseline,
      spread: spread,
      z: z,
      setsRecent: setsBetween(0, recentDays - 1),
      setsUsual: hasEarlier ? earlier / (baselineDays / 7) : null,
      level: level,
    );
  }

  static double _mean(List<double> values) => values.reduce((a, b) => a + b) / values.length;

  static double _sd(List<double> values, double mean) {
    if (values.length < 2) {
      return 0;
    }
    final variance =
        values.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) / (values.length - 1);
    return sqrt(variance);
  }
}
