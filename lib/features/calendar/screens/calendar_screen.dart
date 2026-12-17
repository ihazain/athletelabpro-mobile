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

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/core/widgets/view_switch.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/calendar/widgets/upcoming_events.dart';
import 'package:wger/features/routines/models/day_data.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/routines_notifier.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// What the program and the calendar have on one day: training days first by their time,
/// then the events by theirs, all-day ones before the timed ones
class CalendarDayContent {
  final List<DayData> trainings;
  final List<CalendarDate> events;

  const CalendarDayContent(this.trainings, this.events);

  bool get isEmpty => trainings.isEmpty && events.isEmpty;

  static CalendarDayContent of(DateTime day, List<DayData> dayData, List<CalendarDate> dates) {
    final events = [
      for (final date in dates)
        if (calendarDateCovers(date, day)) date,
    ];
    mergeSort(events, compare: (a, b) => (a.startTime ?? '').compareTo(b.startTime ?? ''));
    return CalendarDayContent(plannedOn(day, dayData), events);
  }
}

/// The program's training days and the team's and own events the athlete sees
class _Program {
  final List<DayData> dayData;
  final Set<DateTime> trained;
  final String routineName;

  const _Program(this.dayData, this.trained, this.routineName);
}

/// The athlete's calendar: the program's training days and the events, as an agenda under
/// the week or under the month. A swipe or the switch changes between the two.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);

    // The schedule needs the full structure of the current program
    final routine = ref.watch(routinesRiverpodProvider).value?.currentRoutine;
    final isOnline = ref.watch(networkStatusProvider);
    if (isOnline && routine != null && !routine.isHydrated) {
      ref.watch(routineHydrationProvider(routine.id!));
    }
    final zone = ref.watch(userProfileProvider).value?.timeZone;
    final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];
    final program = _Program(
      routine?.dayData ?? const <DayData>[],
      trainedDays(sessions, zone),
      routine?.name ?? '',
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(i18n.calendar),
        bottom: ViewSwitch(
          controller: _tabs,
          sections: [
            PillSegment(
              i18n.calendarViewAgenda,
              icon: Icons.view_agenda_outlined,
              key: const ValueKey('calendar-show-agenda'),
            ),
            PillSegment(
              i18n.calendarViewMonth,
              icon: Icons.calendar_month_outlined,
              key: const ValueKey('calendar-show-month'),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [_AgendaTab(program), _MonthTab(program)],
      ),
    );
  }
}

/// Bottom padding of a list in a tab, so its end scrolls clear of the floating nav bar
/// The days a bit away from the edges: 7 % of the width on each side, at least 16
EdgeInsets _listPadding(BuildContext context) {
  final side = (MediaQuery.sizeOf(context).width * 0.07).clamp(16.0, 40.0);
  return EdgeInsets.fromLTRB(side, 4, side, 24 + MediaQuery.paddingOf(context).bottom);
}

/// The week stays at the top; under it the selected day and the following weeks' days that
/// have something scroll
class _AgendaTab extends ConsumerStatefulWidget {
  final _Program program;

  const _AgendaTab(this.program);

  @override
  ConsumerState<_AgendaTab> createState() => _AgendaTabState();
}

class _AgendaTabState extends ConsumerState<_AgendaTab> with AutomaticKeepAliveClientMixin {
  late DateTime _selected = calendarDay(DateTime.now());
  late DateTime _anchor = _selected;
  int _direction = 1;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final today = calendarDay(DateTime.now());
    final program = widget.program;

    final weeks = agendaWeeks(_anchor, month: false);
    final last = DateTime(_selected.year, _selected.month, _selected.day + calendarDaysAhead);
    final dates =
        ref.watch(calendarRangeProvider((_selected, last))).value ?? const <CalendarDate>[];
    final weekDates =
        ref.watch(calendarRangeProvider((weeks.first.first, weeks.first.last))).value ??
        const <CalendarDate>[];

    // The selected day always, the following ones only with something on them
    final days = [
      for (var i = 0; i <= calendarDaysAhead; i++)
        (
          DateTime(_selected.year, _selected.month, _selected.day + i),
          CalendarDayContent.of(
            DateTime(_selected.year, _selected.month, _selected.day + i),
            program.dayData,
            dates,
          ),
        ),
    ].where((entry) => entry.$1 == _selected || !entry.$2.isEmpty).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: AgendaDays(
            weeks: weeks,
            selected: _selected,
            today: today,
            month: false,
            anchor: _anchor,
            direction: _direction,
            dayData: program.dayData,
            trained: program.trained,
            marks: (day) => calendarEventMarks(weekDates, day),
            onSelect: (day) => setState(() => _selected = day),
            onMove: (direction) => setState(() {
              _direction = direction;
              _anchor = DateTime(_anchor.year, _anchor.month, _anchor.day + 7 * direction);
            }),
            onToday: () => setState(() {
              _selected = today;
              _anchor = today;
            }),
          ),
        ),
        Expanded(
          child: ListView(
            key: const ValueKey('calendar-agenda'),
            padding: _listPadding(context),
            children: [
              for (final (day, content) in days) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 8),
                  child: Text(
                    calendarDayLabel(i18n, locale, day, today),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (content.isEmpty)
                  _Nothing(i18n.calendarNothingOnDay)
                else
                  _DayEntries(content: content, routineName: program.routineName),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The month stays at the top; under it the selected day scrolls
class _MonthTab extends ConsumerStatefulWidget {
  final _Program program;

  const _MonthTab(this.program);

  @override
  ConsumerState<_MonthTab> createState() => _MonthTabState();
}

class _MonthTabState extends ConsumerState<_MonthTab> with AutomaticKeepAliveClientMixin {
  late DateTime _selected = calendarDay(DateTime.now());
  late DateTime _anchor = DateTime(_selected.year, _selected.month);
  int _direction = 1;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final today = calendarDay(DateTime.now());
    final program = widget.program;

    final weeks = agendaWeeks(_anchor, month: true);
    final dates =
        ref.watch(calendarRangeProvider((weeks.first.first, weeks.last.last))).value ??
        const <CalendarDate>[];
    final content = CalendarDayContent.of(_selected, program.dayData, dates);

    return Column(
      key: const ValueKey('calendar-month'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: AgendaDays(
            weeks: weeks,
            selected: _selected,
            today: today,
            month: true,
            anchor: _anchor,
            direction: _direction,
            dayData: program.dayData,
            trained: program.trained,
            marks: (day) => calendarEventMarks(dates, day),
            onSelect: (day) => setState(() => _selected = day),
            onMove: (direction) => setState(() {
              _direction = direction;
              _anchor = DateTime(_anchor.year, _anchor.month + direction);
            }),
            onToday: () => setState(() {
              _selected = today;
              _anchor = DateTime(today.year, today.month);
            }),
          ),
        ),
        Expanded(
          child: ListView(
            padding: _listPadding(context),
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 8),
                child: Text(
                  calendarDayLabel(i18n, locale, _selected, today),
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (content.isEmpty)
                _Nothing(i18n.calendarNothingOnDay)
              else
                _DayEntries(content: content, routineName: program.routineName),
            ],
          ),
        ),
      ],
    );
  }
}

class _Nothing extends StatelessWidget {
  final String text;

  const _Nothing(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: agendaIndent, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// The trainings and events of one day, one row each
class _DayEntries extends StatelessWidget {
  final CalendarDayContent content;
  final String routineName;

  const _DayEntries({required this.content, required this.routineName});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in content.trainings)
          Padding(
            key: ValueKey('calendar-training-${entry.day!.id}'),
            padding: const EdgeInsets.only(left: agendaIndent, bottom: 10, top: 2),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            entry.day!.startTimeLabel,
                            routineName,
                          ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          entry.day!.name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        for (final date in content.events)
          CalendarEventRow(key: ValueKey('calendar-date-${date.key}'), date: date),
      ],
    );
  }
}
