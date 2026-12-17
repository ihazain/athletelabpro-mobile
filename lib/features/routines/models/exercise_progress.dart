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

import 'package:wger/core/consts.dart';
import 'package:wger/features/routines/models/log.dart';
import 'package:wger/features/routines/models/session.dart';

/// Estimated one-rep max of a set in kg (Epley), null without a weight or repetitions
double? estimatedOneRepMax(Log log) {
  final weight = log.weight?.toDouble();
  final reps = log.repetitions?.toDouble();
  if (weight == null || reps == null || log.repetitionsUnitId != REP_UNIT_REPETITIONS_ID) {
    return null;
  }
  if (weight <= 0 || reps < 1) {
    return null;
  }
  final kg = log.weightUnitId == WEIGHT_UNIT_LB ? weight * 0.45359237 : weight;
  return reps == 1 ? kg : kg * (1 + reps / 30);
}

/// How one exercise developed: its best estimated one-rep max per training day
class ExerciseProgress {
  final int exerciseId;

  /// Day and best estimated one-rep max in kg, oldest first
  final List<(DateTime, double)> days;

  /// The set with the highest estimate on the last day
  final Log best;

  const ExerciseProgress(this.exerciseId, this.days, this.best);

  /// From the first to the last day, as a share of the first; null with one day only
  double? get change => days.length < 2 ? null : (days.last.$2 - days.first.$2) / days.first.$2;
}

/// The exercises with weight and repetitions logged in the [weeks] weeks up to [today], the
/// most recently trained first. Days count in the owner's time zone [zone].
List<ExerciseProgress> exerciseProgress(
  List<WorkoutSession> sessions,
  String? zone,
  DateTime today, {
  int weeks = 12,
}) {
  final last = DateTime(today.year, today.month, today.day);
  final first = DateTime(last.year, last.month, last.day - 7 * weeks + 1);
  final best = <int, Map<DateTime, (double, Log)>>{};
  for (final session in sessions) {
    final day = session.localDayIn(zone);
    if (day.isBefore(first) || day.isAfter(last)) {
      continue;
    }
    for (final log in session.logs) {
      final estimate = estimatedOneRepMax(log);
      if (estimate == null) {
        continue;
      }
      final days = best.putIfAbsent(log.exerciseId, () => {});
      final current = days[day];
      if (current == null || estimate > current.$1) {
        days[day] = (estimate, log);
      }
    }
  }

  final out = [
    for (final MapEntry(key: exerciseId, value: days) in best.entries)
      () {
        final sorted = days.keys.toList()..sort();
        return ExerciseProgress(exerciseId, [
          for (final day in sorted) (day, days[day]!.$1),
        ], days[sorted.last]!.$2);
      }(),
  ];
  out.sort((a, b) => b.days.last.$1.compareTo(a.days.last.$1));
  return out;
}

/// Sessions and sets of the last weeks up to today and of as many weeks before them
class TrainingSummary {
  final int sessions;
  final int sets;
  final int sessionsBefore;
  final int setsBefore;

  const TrainingSummary(this.sessions, this.sets, this.sessionsBefore, this.setsBefore);

  static TrainingSummary of(
    List<WorkoutSession> sessions,
    String? zone,
    DateTime today, {
    int weeks = 4,
  }) {
    final last = DateTime(today.year, today.month, today.day);
    final first = DateTime(last.year, last.month, last.day - 7 * weeks + 1);
    final firstBefore = DateTime(first.year, first.month, first.day - 7 * weeks);
    var (count, sets, countBefore, setsBefore) = (0, 0, 0, 0);
    for (final session in sessions) {
      final day = session.localDayIn(zone);
      if (day.isAfter(last) || day.isBefore(firstBefore)) {
        continue;
      }
      if (day.isBefore(first)) {
        countBefore++;
        setsBefore += session.logs.length;
      } else {
        count++;
        sets += session.logs.length;
      }
    }
    return TrainingSummary(count, sets, countBefore, setsBefore);
  }
}

/// Weeks in a row, up to this week, with at least one session. This week counts only once
/// trained in, so an open week does not break a streak that ran up to last week.
int weekStreak(List<WorkoutSession> sessions, String? zone, DateTime today) {
  DateTime monday(DateTime day) => DateTime(day.year, day.month, day.day - (day.weekday - 1));
  final weeks = {for (final session in sessions) monday(session.localDayIn(zone))};
  var week = monday(DateTime(today.year, today.month, today.day));
  if (!weeks.contains(week)) {
    week = DateTime(week.year, week.month, week.day - 7);
  }
  var streak = 0;
  while (weeks.contains(week)) {
    streak++;
    week = DateTime(week.year, week.month, week.day - 7);
  }
  return streak;
}

/// Days of this week (Monday to [today]'s Sunday) with a session
int trainedThisWeek(List<WorkoutSession> sessions, String? zone, DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
  final sunday = DateTime(monday.year, monday.month, monday.day + 6);
  return {
    for (final session in sessions)
      if (!session.localDayIn(zone).isBefore(monday) && !session.localDayIn(zone).isAfter(sunday))
        session.localDayIn(zone),
  }.length;
}

/// Exercises whose last day is their best so far and above their first
int newBests(List<ExerciseProgress> progress) => progress
    .where(
      (p) =>
          p.days.length > 1 &&
          p.days.last.$2 > p.days.first.$2 &&
          p.days.last.$2 >= p.days.map((d) => d.$2).reduce((a, b) => a > b ? a : b),
    )
    .length;

/// Sessions and sets per week (Monday first) for the [weeks] weeks up to [today]'s, oldest
/// first. Days count in the owner's time zone [zone].
List<(DateTime, int, int)> weeklyTraining(
  List<WorkoutSession> sessions,
  String? zone,
  DateTime today, {
  int weeks = 12,
}) {
  final day = DateTime(today.year, today.month, today.day);
  final current = DateTime(day.year, day.month, day.day - (day.weekday - 1));
  final mondays = [
    for (var i = weeks - 1; i >= 0; i--) DateTime(current.year, current.month, current.day - 7 * i),
  ];
  final counts = {for (final monday in mondays) monday: (0, 0)};
  for (final session in sessions) {
    final local = session.localDayIn(zone);
    final monday = DateTime(local.year, local.month, local.day - (local.weekday - 1));
    final count = counts[monday];
    if (count != null) {
      counts[monday] = (count.$1 + 1, count.$2 + session.logs.length);
    }
  }
  return [for (final monday in mondays) (monday, counts[monday]!.$1, counts[monday]!.$2)];
}
