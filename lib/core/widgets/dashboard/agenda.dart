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

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/date.dart';
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/widgets/craft_button.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/calendar/widgets/upcoming_events.dart';
import 'package:wger/features/routines/models/day_data.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/routines_notifier.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/features/routines/screens/gym_mode.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// Left edge of the section titles on Home (agenda day, coach notes)
const agendaInset = 10.0;

/// How far the items under such a title are indented
const agendaIndent = 8.0;

/// Midnight of the calendar day of [date]
DateTime calendarDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// Monday of the week of [date]
DateTime mondayOf(DateTime date) {
  final day = calendarDay(date);
  return DateTime(day.year, day.month, day.day - (day.weekday - DateTime.monday));
}

/// The calendar days with a session, each counted for the day it started on in the
/// owner's time zone
Set<DateTime> trainedDays(List<WorkoutSession> sessions, String? zone) =>
    sessions.map((session) => session.localDayIn(zone)).toSet();

/// The training days the program schedules on [date]: rest days left out, a day the
/// fixed weekly schedule lists twice only once. Days with a start time come first by their
/// time, the others keep the program's order.
List<DayData> plannedOn(DateTime date, List<DayData> dayData) {
  final planned = <DayData>[];
  for (final entry in dayData) {
    final day = entry.day;
    if (day == null || day.isRest || !entry.date.isSameDayAs(date)) {
      continue;
    }
    if (planned.every((other) => other.day!.id != day.id)) {
      planned.add(entry);
    }
  }
  mergeSort(
    planned,
    compare: (a, b) => (a.day!.startTimeLabel ?? '~').compareTo(b.day!.startTimeLabel ?? '~'),
  );
  return planned;
}

/// The weeks shown: the one of [anchor], or all weeks touching its month. Dates step
/// by calendar day, so a DST switch neither skips nor repeats one.
List<List<DateTime>> agendaWeeks(DateTime anchor, {required bool month}) {
  final first = month ? DateTime(anchor.year, anchor.month) : anchor;
  final last = month ? DateTime(anchor.year, anchor.month + 1, 0) : anchor;
  final weeks = <List<DateTime>>[];
  var monday = mondayOf(first);
  while (!monday.isAfter(last)) {
    weeks.add([for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)]);
    monday = DateTime(monday.year, monday.month, monday.day + 7);
  }
  return weeks;
}

/// The week with the program's training days and the events marked and, below it, what is
/// on the selected day. With [below] the week stays at the top and the day and [below]
/// scroll under it; without, both are one block (the grid of wide screens).
class DashboardAgendaWidget extends ConsumerStatefulWidget {
  /// With it the week stays at the top of the page and this scrolls under it
  final List<Widget>? below;

  /// Stays under the selected day, above [below]
  final List<Widget> pinned;

  const DashboardAgendaWidget({this.below, this.pinned = const [], super.key});

  /// The selected day takes at most this part of the height, longer days scroll
  static const dayShare = 0.3;

  /// Below this height nothing but the week stays, all else scrolls
  static const pinHeight = 560.0;

  @override
  ConsumerState<DashboardAgendaWidget> createState() => _DashboardAgendaWidgetState();
}

class _DashboardAgendaWidgetState extends ConsumerState<DashboardAgendaWidget> {
  late DateTime _selected = calendarDay(DateTime.now());
  late DateTime _anchor = _selected;

  /// Direction of the last move, so the next weeks slide in from that side
  int _direction = 1;

  void _move(int direction) {
    setState(() {
      _direction = direction;
      _anchor = DateTime(_anchor.year, _anchor.month, _anchor.day + 7 * direction);
    });
  }

  void _goToday() {
    setState(() {
      _selected = calendarDay(DateTime.now());
      _anchor = _selected;
    });
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final today = calendarDay(DateTime.now());

    final zone = ref.watch(userProfileProvider).value?.timeZone;
    final routine = ref.watch(routinesRiverpodProvider).value?.currentRoutine;
    final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];

    // The schedule needs the full structure of the current program
    final isOnline = ref.watch(networkStatusProvider);
    if (isOnline && routine != null && !routine.isHydrated) {
      ref.watch(routineHydrationProvider(routine.id!));
    }
    final dayData = routine?.dayData ?? const <DayData>[];
    final trained = trainedDays(sessions, zone);
    final weeks = agendaWeeks(_anchor, month: false);

    // The events of the week shown and of the selected day's week, usually the same one
    List<CalendarDate> datesOf(DateTime first, DateTime last) =>
        ref.watch(calendarRangeProvider((first, last))).value ?? const <CalendarDate>[];
    final weekDates = datesOf(weeks.first.first, weeks.first.last);
    final selectedMonday = mondayOf(_selected);
    final dayDates = datesOf(
      selectedMonday,
      DateTime(selectedMonday.year, selectedMonday.month, selectedMonday.day + 6),
    );

    final days = AgendaDays(
      weeks: weeks,
      selected: _selected,
      today: today,
      month: false,
      anchor: _anchor,
      direction: _direction,
      dayData: dayData,
      trained: trained,
      marks: (day) => calendarEventMarks(weekDates, day),
      onSelect: (date) => setState(() => _selected = date),
      onMove: _move,
      onToday: _goToday,
      header: false,
    );
    final day = _DayAgenda(
      date: _selected,
      isToday: _selected == today,
      planned: plannedOn(_selected, dayData),
      events: [
        for (final date in dayDates)
          if (calendarDateCovers(date, _selected)) date,
      ]..sort((a, b) => (a.startTime ?? '').compareTo(b.startTime ?? '')),
      trained: trained.contains(_selected),
      locale: locale,
    );

    final below = widget.below;
    if (below == null) {
      return KeyedSubtree(
        key: const ValueKey('dashboard-agenda'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [days, const SizedBox(height: 12), day],
          ),
        ),
      );
    }

    // Flat on the page: the week, the selected day and the pinned parts stay, the rest of
    // Home scrolls under them. A day with many events scrolls in its own part.
    return LayoutBuilder(
      builder: (context, constraints) {
        final pin = constraints.maxHeight >= DashboardAgendaWidget.pinHeight;
        final dayPart = Padding(padding: const EdgeInsets.only(bottom: 8), child: day);
        return Column(
          key: const ValueKey('dashboard-agenda'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 4), child: days),
            if (pin) ...[
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * DashboardAgendaWidget.dayShare,
                ),
                child: SingleChildScrollView(
                  key: const ValueKey('dashboard-day'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
                  child: dayPart,
                ),
              ),
              for (final part in widget.pinned)
                Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: part),
            ],
            Expanded(
              child: ListView(
                key: const ValueKey('dashboard-list'),
                physics: const AlwaysScrollableScrollPhysics(),
                // The floating nav bar lies over the end of the list
                padding: EdgeInsets.fromLTRB(
                  10,
                  pin ? 0 : 12,
                  10,
                  10 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  if (!pin) ...[dayPart, ...widget.pinned],
                  ...below,
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The month's name, the today button and the week (or all weeks of the month) with the
/// marks of each day. A swipe moves by a week (or month), the weeks slide in from that
/// side. On Home and in the calendar tab.
class AgendaDays extends StatelessWidget {
  final List<List<DateTime>> weeks;
  final DateTime selected;
  final DateTime today;

  /// All weeks of [anchor]'s month instead of one week
  final bool month;
  final DateTime anchor;

  /// Direction of the last move, so the next weeks slide in from that side
  final int direction;
  final List<DayData> dayData;
  final Set<DateTime> trained;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onMove;
  final VoidCallback onToday;

  /// Colours of further marks on a day, e.g. the calendar's events
  final List<Color> Function(DateTime date)? marks;

  /// The month's name and the today button above the days; Home shows the days only
  final bool header;

  const AgendaDays({
    super.key,
    required this.weeks,
    required this.selected,
    required this.today,
    required this.month,
    required this.anchor,
    required this.direction,
    required this.dayData,
    required this.trained,
    required this.onSelect,
    required this.onMove,
    required this.onToday,
    this.marks,
    this.header = true,
  });

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();

    final title = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        DateFormat.yMMMM(locale).format(weeks.first.last),
        // Clearly below the page title
        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    // The weekday letters: fixed above a month, sliding along with a single week
    final labels = Row(
      children: [
        for (final date in weeks.first)
          Expanded(
            child: Center(
              child: Text(
                DateFormat.EEEEE(locale).format(date),
                style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (header)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: title),
              IconButton(
                key: const ValueKey('agenda-today'),
                visualDensity: VisualDensity.compact,
                tooltip: i18n.today,
                onPressed: onToday,
                icon: _TodayIcon(day: today.day),
              ),
            ],
          ),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity.abs() > 150) {
              onMove(velocity < 0 ? 1 : -1);
            }
          },
          child: Column(
            children: [
              if (month) ...[labels, const SizedBox(height: 4)],
              // The weeks slide in from the side the swipe went to
              ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final incoming = child.key == ValueKey(weeks.first.first);
                    final from = Offset(
                      incoming ? direction.toDouble() : -direction.toDouble(),
                      0,
                    );
                    return SlideTransition(
                      position: Tween(begin: from, end: Offset.zero).animate(animation),
                      child: child,
                    );
                  },
                  child: Column(
                    key: ValueKey(weeks.first.first),
                    children: [
                      if (!month) ...[labels, const SizedBox(height: 4)],
                      for (final week in weeks)
                        Row(
                          children: [
                            for (final date in week)
                              Expanded(
                                child: _DayCell(
                                  date: date,
                                  isToday: date == today,
                                  isSelected: date == selected,
                                  isOutside: month && date.month != anchor.month,
                                  planned: plannedOn(date, dayData).isNotEmpty,
                                  trained: trained.contains(date),
                                  marks: marks?.call(date) ?? const [],
                                  onTap: () => onSelect(date),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A calendar leaf with today's number, like the "today" button of calendar apps
class _TodayIcon extends StatelessWidget {
  final int day;

  const _TodayIcon({required this.day});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 28,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.8),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(4),
          topRight: Radius.circular(4),
          bottomLeft: Radius.circular(4),
          bottomRight: Radius.circular(10),
        ),
      ),
      child: Text(
        '$day',
        style: TextStyle(
          color: scheme.surface,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime date;
  final bool isToday;
  final bool isSelected;
  final bool isOutside;
  final bool planned;
  final bool trained;
  final VoidCallback onTap;

  const _DayCell({
    required this.date,
    required this.isToday,
    required this.isSelected,
    required this.isOutside,
    required this.planned,
    required this.trained,
    required this.onTap,
    this.marks = const [],
  });

  /// Colours of further marks after the program's, e.g. the calendar's events
  final List<Color> marks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = isSelected
        ? scheme.onPrimaryContainer
        : isToday
        ? scheme.primary
        : isOutside
        ? scheme.onSurfaceVariant.withValues(alpha: 0.5)
        : scheme.onSurface;

    return Semantics(
      selected: isSelected,
      button: true,
      child: InkResponse(
        key: ValueKey('agenda-day-${date.month}-${date.day}'),
        onTap: onTap,
        radius: 22,
        child: SizedBox(
          height: 50,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: isSelected
                    ? BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle)
                    : null,
                child: Text(
                  '${date.day}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: color,
                    fontWeight: isToday || isSelected ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    key: trained
                        ? const ValueKey('agenda-mark-trained')
                        : planned
                        ? const ValueKey('agenda-mark-planned')
                        : null,
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: trained ? scheme.primary : null,
                      border: planned && !trained
                          ? Border.all(color: scheme.primary, width: 1.4)
                          : null,
                    ),
                  ),
                  for (final mark in marks.take(2))
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(left: 2),
                      decoration: BoxDecoration(color: mark, shape: BoxShape.circle),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What one day has: each training of the program with a start button and the events,
/// or a note
class _DayAgenda extends StatelessWidget {
  final DateTime date;
  final bool isToday;
  final List<DayData> planned;
  final List<CalendarDate> events;
  final bool trained;
  final String locale;

  const _DayAgenda({
    required this.date,
    required this.isToday,
    required this.planned,
    required this.events,
    required this.trained,
    required this.locale,
  });

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final label = DateFormat.MMMEd(locale).format(date);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: agendaInset - 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                (isToday ? '${i18n.today} · $label' : label).toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: isToday ? theme.colorScheme.primary : muted,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              if (trained)
                Row(
                  key: const ValueKey('agenda-trained-badge'),
                  children: [
                    Icon(Icons.check_circle, size: 16, color: theme.colorScheme.primary),
                    const SizedBox(width: 4),
                    Text(i18n.agendaTrained, style: theme.textTheme.labelMedium),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          // One indent under the day, like the coach notes under their title
          Padding(
            padding: const EdgeInsets.only(left: agendaIndent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (planned.isEmpty && events.isEmpty)
                  Text(
                    i18n.agendaNothingPlanned,
                    key: const ValueKey('agenda-nothing-planned'),
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                for (final entry in planned) _AgendaEntry(entry: entry),
              ],
            ),
          ),
          // Indented by the rows themselves, like in the calendar tab
          for (final date in events)
            CalendarEventRow(key: ValueKey('agenda-event-${date.key}'), date: date),
        ],
      ),
    );
  }
}

class _AgendaEntry extends StatelessWidget {
  final DayData entry;

  const _AgendaEntry({required this.entry});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final day = entry.day!;
    final exercises = {
      for (final slot in entry.slots)
        for (final config in slot.setConfigs) config.exerciseId,
    }.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day.nameWithType,
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  [?day.startTimeLabel, i18n.homeExerciseCount(exercises)].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          CraftButton(
            key: ValueKey('agenda-start-${day.id}'),
            icon: const Icon(Icons.play_arrow, size: 18),
            label: Text(i18n.start),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () => Navigator.of(context).pushNamed(
              GymModeScreen.routeName,
              arguments: GymModeArguments(day.routineId, day.id!, entry.iteration),
            ),
          ),
        ],
      ),
    );
  }
}
