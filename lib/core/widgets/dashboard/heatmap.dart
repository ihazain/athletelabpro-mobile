/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2020 - 2026 wger Team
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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/visualization_tokens.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

const heatmapLevels = 4;

class HeatCell {
  final DateTime date;
  final int sessions;
  final int sets;
  final int level;
  final bool isFuture;

  const HeatCell({
    required this.date,
    required this.sessions,
    required this.sets,
    required this.level,
    required this.isFuture,
  });
}

/// [weeks] weeks from Monday to Sunday up to the week of [today], each day shaded from
/// 0 to 4 by the sets logged on it relative to the busiest day. A day with a session
/// but no sets gets the lowest shade. Days count in the owner's time zone.
List<List<HeatCell>> heatmapWeeks(
  DateTime today,
  int weeks,
  List<WorkoutSession> sessions,
  String? zone,
) {
  final last = calendarDay(today);
  final sessionCount = <DateTime, int>{};
  final setCount = <DateTime, int>{};
  for (final session in sessions) {
    final day = session.localDayIn(zone);
    sessionCount[day] = (sessionCount[day] ?? 0) + 1;
    setCount[day] = (setCount[day] ?? 0) + session.logs.length;
  }

  final firstMonday = mondayOf(last);
  final start = DateTime(firstMonday.year, firstMonday.month, firstMonday.day - 7 * (weeks - 1));
  final dates = [
    for (var i = 0; i < weeks * 7; i++) DateTime(start.year, start.month, start.day + i),
  ];
  final busiest = dates
      .where((date) => !date.isAfter(last))
      .fold<int>(0, (most, date) => max(most, setCount[date] ?? 0));

  final cells = [
    for (final date in dates)
      () {
        final isFuture = date.isAfter(last);
        final sets = isFuture ? 0 : setCount[date] ?? 0;
        final count = isFuture ? 0 : sessionCount[date] ?? 0;
        final level = sets > 0
            ? max(1, (heatmapLevels * sets / busiest).ceil())
            : (count > 0 ? 1 : 0);
        return HeatCell(date: date, sessions: count, sets: sets, level: level, isFuture: isFuture);
      }(),
  ];
  return [for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7)];
}

/// Training of the last weeks as one square per day, as many weeks as fit the width
class DashboardHeatmapWidget extends ConsumerWidget {
  const DashboardHeatmapWidget({super.key});

  static const double cell = 13;
  static const double gap = 3;
  static const int maxWeeks = 53;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final zone = ref.watch(userProfileProvider).value?.timeZone;
    final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];
    final empty = theme.colorScheme.onSurface.withValues(alpha: 0.07);

    Color shade(HeatCell day) => day.isFuture
        ? Colors.transparent
        : day.level == 0
        ? empty
        : VizColors.sequential[day.level.clamp(1, VizColors.sequential.length - 1)];

    // Flat on the page under a hairline, like the status above
    return Padding(
      key: const ValueKey('dashboard-heatmap'),
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: agendaInset),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final count = min(maxWeeks, ((constraints.maxWidth + gap) / (cell + gap)).floor());
            final weeks = heatmapWeeks(DateTime.now(), count, sessions, zone);
            // The squares grow a little so the weeks fill the whole width
            final size = (constraints.maxWidth - gap * (count - 1)) / count;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i18n.heatmap.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final (index, week) in weeks.indexed)
                      SizedBox(
                        width: size + (index == weeks.length - 1 ? 0 : gap),
                        child: Text(
                          week.any((day) => day.date.day == 1)
                              ? DateFormat.MMM(
                                  locale,
                                ).format(week.firstWhere((day) => day.date.day == 1).date)
                              : '',
                          overflow: TextOverflow.visible,
                          softWrap: false,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 9,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (index, week) in weeks.indexed)
                      Padding(
                        padding: EdgeInsets.only(right: index == weeks.length - 1 ? 0 : gap),
                        child: Column(
                          children: [
                            for (final day in week)
                              Tooltip(
                                message: day.isFuture
                                    ? ''
                                    : i18n.heatmapDay(
                                        DateFormat.MMMd(locale).format(day.date),
                                        day.sets,
                                      ),
                                child: Container(
                                  key: ValueKey('heat-${day.date.month}-${day.date.day}'),
                                  width: size,
                                  height: size,
                                  margin: const EdgeInsets.only(bottom: gap),
                                  decoration: BoxDecoration(
                                    color: shade(day),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
