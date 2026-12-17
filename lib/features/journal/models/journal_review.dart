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

import 'package:wger/features/journal/models/journal_entry.dart';

enum JournalReviewKind { week, month, year }

/// A period of the review: its first and last calendar day (UTC midnight, inclusive)
class JournalPeriod {
  final JournalReviewKind kind;
  final DateTime start;
  final DateTime end;

  const JournalPeriod(this.kind, this.start, this.end);

  /// The week (from Monday), month or year that holds [day]
  factory JournalPeriod.of(JournalReviewKind kind, DateTime day) {
    final d = DateTime.utc(day.year, day.month, day.day);
    switch (kind) {
      case JournalReviewKind.week:
        final start = d.subtract(Duration(days: d.weekday - DateTime.monday));
        return JournalPeriod(kind, start, start.add(const Duration(days: 6)));
      case JournalReviewKind.month:
        return JournalPeriod(
          kind,
          DateTime.utc(d.year, d.month),
          DateTime.utc(d.year, d.month + 1, 0),
        );
      case JournalReviewKind.year:
        return JournalPeriod(kind, DateTime.utc(d.year), DateTime.utc(d.year, 12, 31));
    }
  }

  JournalPeriod get previous => JournalPeriod.of(kind, start.subtract(const Duration(days: 1)));

  JournalPeriod get next => JournalPeriod.of(kind, end.add(const Duration(days: 1)));

  bool contains(DateTime day) => !day.isBefore(start) && !day.isAfter(end);

  /// Days of the period that have begun by [today]
  int daysUntil(DateTime today) {
    if (today.isBefore(start)) {
      return 0;
    }
    final last = today.isAfter(end) ? end : today;
    return last.difference(start).inDays + 1;
  }
}

/// The ratings of an entry in a fixed order: the morning (mood, energy, sleep, soreness,
/// stress), then the evening (mood, energy, strain)
List<int?> journalRatingValues(JournalEntry entry) => [
  entry.mood,
  entry.energy,
  entry.sleep,
  entry.soreness,
  entry.stress,
  entry.eveningMood,
  entry.eveningEnergy,
  entry.strain,
];

/// Length of [journalRatingValues]
const journalRatingCount = 8;

/// Positions in [journalRatingValues] where a lower value is the better one
const journalLowerIsBetter = {3, 4};

/// What a period of the journal adds up to
class JournalReview {
  final JournalPeriod period;

  /// Days of the period with at least one entry
  final int written;

  /// Days of the period that have begun
  final int days;

  /// Average of each rating (order of [journalRatingValues]), null without any value
  final List<double?> averages;

  /// The averages per day (week, month) or per month (year), for the chart. Each point is
  /// (index of the day or month in the period, averages in the order of the ratings).
  final List<(int, List<double?>)> points;

  const JournalReview({
    required this.period,
    required this.written,
    required this.days,
    required this.averages,
    required this.points,
  });

  factory JournalReview.of(List<JournalEntry> entries, JournalPeriod period, DateTime today) {
    final inPeriod = entries.where((e) => period.contains(e.date)).toList();
    final buckets = <int, List<JournalEntry>>{};
    for (final entry in inPeriod) {
      final index = period.kind == JournalReviewKind.year
          ? entry.date.month - 1
          : entry.date.difference(period.start).inDays;
      buckets.putIfAbsent(index, () => []).add(entry);
    }
    return JournalReview(
      period: period,
      written: inPeriod.map((e) => e.date).toSet().length,
      days: period.daysUntil(today),
      averages: _averages(inPeriod),
      points: [
        for (final index in buckets.keys.toList()..sort()) (index, _averages(buckets[index]!)),
      ],
    );
  }

  static List<double?> _averages(List<JournalEntry> entries) {
    return [
      for (var rating = 0; rating < journalRatingCount; rating++)
        _mean([
          for (final entry in entries)
            if (journalRatingValues(entry)[rating] != null) journalRatingValues(entry)[rating]!,
        ]),
    ];
  }

  static double? _mean(List<int> values) =>
      values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
}
