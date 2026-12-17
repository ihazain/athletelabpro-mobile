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

import 'package:flutter_test/flutter_test.dart';
import 'package:wger/features/journal/models/journal_entry.dart';
import 'package:wger/features/journal/models/journal_review.dart';

DateTime day(int month, int d, [int year = 2026]) => DateTime.utc(year, month, d);

void main() {
  group('JournalPeriod', () {
    test('a week runs from Monday to Sunday, also across a month end', () {
      final week = JournalPeriod.of(JournalReviewKind.week, day(11, 19));
      expect((week.start, week.end), (day(11, 16), day(11, 22)));
      final across = JournalPeriod.of(JournalReviewKind.week, day(12, 1));
      expect((across.start, across.end), (day(11, 30), day(12, 6)));
    });

    test('months and years have their real length, February in a leap year too', () {
      final february = JournalPeriod.of(JournalReviewKind.month, day(2, 10, 2028));
      expect((february.start, february.end), (day(2, 1, 2028), day(2, 29, 2028)));
      final year = JournalPeriod.of(JournalReviewKind.year, day(11, 19));
      expect((year.start, year.end), (day(1, 1), day(12, 31)));
    });

    test('previous and next step one whole period', () {
      final month = JournalPeriod.of(JournalReviewKind.month, day(1, 15));
      expect(month.previous.start, day(12, 1, 2025));
      expect(month.previous.end, day(12, 31, 2025));
      expect(month.next.start, day(2, 1));
    });

    test('only the days begun by today count, the first and last day included', () {
      final week = JournalPeriod.of(JournalReviewKind.week, day(11, 19));
      expect(week.daysUntil(day(11, 16)), 1);
      expect(week.daysUntil(day(11, 19)), 4);
      expect(week.daysUntil(day(11, 30)), 7);
      expect(week.next.daysUntil(day(11, 19)), 0);
    });
  });

  group('JournalReview', () {
    final entries = [
      JournalEntry(date: day(11, 15), mood: 1), // the Sunday before
      JournalEntry(date: day(11, 16), mood: 4, sleep: 2),
      JournalEntry(date: day(11, 16), mood: 2), // second entry of the same day
      JournalEntry(date: day(11, 18), note: 'Only text'),
      JournalEntry(date: day(11, 19), mood: 3, soreness: 5),
    ];

    test('counts written days once and averages only the given values', () {
      final review = JournalReview.of(
        entries,
        JournalPeriod.of(JournalReviewKind.week, day(11, 19)),
        day(11, 19),
      );
      expect((review.written, review.days), (3, 4));
      expect(review.averages, [3.0, null, 2.0, 5.0, null, null, null, null]);
      expect(review.points.map((p) => p.$1), [0, 2, 3]);
      expect(review.points.first.$2.first, 3.0);
    });

    test('a year groups the days by month', () {
      final review = JournalReview.of(
        [...entries, JournalEntry(date: day(3, 2), mood: 5)],
        JournalPeriod.of(JournalReviewKind.year, day(11, 19)),
        day(11, 19),
      );
      expect(review.points.map((p) => p.$1), [2, 10]);
      expect(review.points.last.$2.first, 2.5);
    });
  });
}
