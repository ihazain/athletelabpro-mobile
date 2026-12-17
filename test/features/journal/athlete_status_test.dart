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
import 'package:wger/features/journal/models/athlete_status.dart';
import 'package:wger/features/journal/models/journal_entry.dart';

final today = DateTime.utc(2026, 11, 19);

DateTime ago(int days) => DateTime.utc(today.year, today.month, today.day - days);

/// One entry per day for [days] (days back), all four ratings at [value]
List<JournalEntry> rated(Iterable<int> days, int value, {int? soreness}) => [
  for (final day in days)
    JournalEntry(
      date: ago(day),
      mood: value,
      energy: value,
      sleep: value,
      soreness: soreness ?? (JournalEntry.scaleMax + 1 - value),
    ),
];

/// A baseline (days 7 to 34) alternating between 3 and 4, so it has a spread
List<JournalEntry> baseline() => [
  for (var day = 7; day < 35; day++) ...rated([day], day.isEven ? 3 : 4),
];

void main() {
  group('wellness of an entry', () {
    test('mood, energy, sleep and reversed soreness, as 0 to 100', () {
      final best = JournalEntry(date: today, mood: 5, energy: 5, sleep: 5, soreness: 1);
      final worst = JournalEntry(date: today, mood: 1, energy: 1, sleep: 1, soreness: 5);
      expect(AthleteStatus.wellnessOf(best), 100);
      expect(AthleteStatus.wellnessOf(worst), 0);
      // (3 + 4 + 2) / 3 = 3, so half way
      expect(
        AthleteStatus.wellnessOf(JournalEntry(date: today, mood: 3, sleep: 2, soreness: 2)),
        50,
      );
      expect(AthleteStatus.wellnessOf(JournalEntry(date: today, note: 'Text only')), isNull);
    });

    test('stress counts reversed, the evening check-in not at all', () {
      expect(AthleteStatus.wellnessOf(JournalEntry(date: today, stress: 5)), 0);
      expect(AthleteStatus.wellnessOf(JournalEntry(date: today, stress: 1)), 100);
      expect(
        AthleteStatus.wellnessOf(
          JournalEntry(date: today, eveningMood: 1, eveningEnergy: 1, strain: 5, sleepHours: 4),
        ),
        isNull,
      );
    });
  });

  group('status level', () {
    AthleteStatus of(List<JournalEntry> entries) =>
        AthleteStatus.of(entries: entries, sets: const [], today: today);

    test('without enough entries it builds the baseline first', () {
      expect(of(rated(List.generate(6, (d) => d + 7), 4)).level, StatusLevel.baseline);
      // A baseline, but only two days of this week
      expect(
        of([
          ...baseline(),
          ...rated([0, 1], 4),
        ]).level,
        StatusLevel.baseline,
      );
    });

    test('a week like the normal one is ready, half a spread below is watch, one is recover', () {
      final normal = of([
        ...baseline(),
        ...rated([0, 1, 2], 3),
        ...rated([3, 4], 4),
      ]);
      expect(normal.level, StatusLevel.ready);
      expect(normal.baseline, closeTo(62.5, 0.01));

      // A recent mean 0.5 to 1 spread below the baseline
      final spread = normal.spread!;
      expect(normal.z!.abs(), lessThan(0.5));
      final watch = of([
        ...baseline(),
        ...rated([0, 1, 2], 3),
      ]);
      expect(watch.z, lessThan(AthleteStatus.watchZ));
      expect(watch.z, greaterThan(AthleteStatus.recoverZ));
      expect(watch.level, StatusLevel.watch);
      expect(spread, greaterThan(AthleteStatus.minSpread));

      final recover = of([
        ...baseline(),
        ...rated([0, 1, 2], 2),
      ]);
      expect(recover.level, StatusLevel.recover);
      expect(recover.wellnessChange, closeTo(25 - 62.5, 0.01));
    });

    test('a tiny change against a constant baseline is not read as a big one', () {
      final status = of([
        ...rated(List.generate(28, (d) => d + 7), 4),
        // 4, 4 and one day of mood 3: 2 points below the constant 75
        ...rated([0, 1], 4),
        JournalEntry(date: ago(2), mood: 3, energy: 4, sleep: 4, soreness: 2),
      ]);
      expect(status.spread, AthleteStatus.minSpread);
      expect(status.level, StatusLevel.ready);
    });
  });

  group('training load', () {
    test('sets of the last 7 days against the usual week of the 4 weeks before', () {
      final status = AthleteStatus.of(
        entries: const [],
        sets: [
          (ago(0), 10),
          (ago(6), 14),
          (ago(7), 20), // counts for the weeks before
          (ago(20), 20),
          (ago(40), 99), // too old
        ],
        today: today,
      );
      expect(status.setsRecent, 24);
      expect(status.setsUsual, 10);
      expect(status.loadChange, closeTo(1.4, 0.001));
      expect(status.days.length, AthleteStatus.shown);
      expect((status.days.last.day, status.days.last.sets), (today, 10));
      expect(status.days.first.day, ago(AthleteStatus.shown - 1));
    });

    test('without earlier training there is nothing to compare', () {
      final status = AthleteStatus.of(entries: const [], sets: [(ago(1), 12)], today: today);
      expect(status.setsUsual, isNull);
      expect(status.loadChange, isNull);
    });
  });
}
