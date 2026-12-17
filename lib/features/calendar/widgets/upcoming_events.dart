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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/calendar/calendar_reminders.dart';
import 'package:wger/features/routines/notifications/workout_notification_content.dart';
import 'package:wger/features/routines/notifications/workout_notification_service.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// The colours of the kinds of event, as on the web (pages.css)
const calendarKindColors = <String, Color>{
  'game': Color(0xFFE5484D),
  'training': Color(0xFF22A06B),
  'meeting': Color(0xFF1E90D6),
  'testing': Color(0xFF7C5CD6),
  'medical': Color(0xFF0FA3A3),
  'travel': Color(0xFFF08C2E),
  'other': Color(0xFF8B8D98),
};

const _answerColors = <CalendarAnswer, Color>{
  CalendarAnswer.yes: Color(0xFF22A06B),
  CalendarAnswer.no: Color(0xFFE5484D),
  CalendarAnswer.maybe: Color(0xFFF08C2E),
};

/// The reasons of a no or a maybe, as the server knows them
const calendarReasons = ['', 'sick', 'school', 'injured', 'other'];

String calendarAnswerLabel(AppLocalizations i18n, CalendarAnswer answer) => switch (answer) {
  CalendarAnswer.yes => i18n.calendarAnswerYes,
  CalendarAnswer.no => i18n.calendarAnswerNo,
  CalendarAnswer.maybe => i18n.calendarAnswerMaybe,
};

String calendarReasonLabel(AppLocalizations i18n, String reason) => switch (reason) {
  'sick' => i18n.calendarReasonSick,
  'school' => i18n.calendarReasonSchool,
  'injured' => i18n.calendarReasonInjured,
  'other' => i18n.calendarReasonOther,
  _ => i18n.calendarReasonNone,
};

/// "Today", "Tomorrow" or the weekday and date
String calendarDayLabel(AppLocalizations i18n, String locale, DateTime day, DateTime today) {
  final days = DateTime(day.year, day.month, day.day).difference(today).inDays;
  if (days == 0) {
    return i18n.calendarDayToday;
  }
  if (days == 1) {
    return i18n.calendarDayTomorrow;
  }
  return DateFormat.MMMEd(locale).format(day);
}

String calendarTimeLabel(AppLocalizations i18n, CalendarDate date) {
  if (date.allDay) {
    return i18n.calendarAllDay;
  }
  return date.endTime == null ? date.startTime! : '${date.startTime}–${date.endTime}';
}

/// The colours of the events on [day], for the marks under its number
List<Color> calendarEventMarks(List<CalendarDate> dates, DateTime day) => [
  for (final date in dates)
    if (calendarDateCovers(date, day))
      calendarKindColors[date.kind] ?? calendarKindColors['other']!,
];

/// Puts the reminders of the coming dates on the phone each time they load, whichever tab
/// is open
class CalendarReminders extends ConsumerWidget {
  final Widget child;

  const CalendarReminders({required this.child, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    ref.listen(upcomingCalendarProvider, (previous, next) {
      final dates = next.value;
      if (dates == null) {
        return;
      }
      scheduleCalendarReminders(
        scheduler: ref.read(calendarReminderSchedulerProvider),
        service: ref.read(workoutNotificationServiceProvider),
        dates: dates,
        labels: CalendarReminderLabels(
          channel: i18n.calendarReminderChannel,
          tomorrowAt: i18n.calendarReminderTomorrowAt,
          tomorrowAllDay: i18n.calendarReminderTomorrowAllDay,
        ),
        workoutLabels: WorkoutNotificationLabels.of(i18n),
      );
    });
    return child;
  }
}

/// One date of an event: the colour of its kind, time, title and details, and the own answer
/// for team events. A tap opens it to answer. Without [day] the row shows only the time.
class CalendarEventRow extends StatelessWidget {
  final CalendarDate date;
  final String? day;

  const CalendarEventRow({super.key, required this.date, this.day});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = calendarKindColors[date.kind] ?? calendarKindColors['other']!;
    final details = [
      date.kindLabel,
      if (date.location.isNotEmpty) date.location,
      if (date.team != null) date.team!,
    ].where((part) => part.isNotEmpty).join(' · ');

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => showCalendarDateSheet(context, date),
      child: Padding(
        padding: const EdgeInsets.only(left: agendaIndent, bottom: 10, top: 2),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 4,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [?day, calendarTimeLabel(i18n, date)].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    Text(
                      date.title,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (details.isNotEmpty)
                      Text(
                        details,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (date.mayReply) _AnswerTag(answer: date.answer),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnswerTag extends StatelessWidget {
  final CalendarAnswer? answer;

  const _AnswerTag({required this.answer});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = answer == null ? scheme.primary : _answerColors[answer]!;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: answer == null ? 0.12 : 0.16),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          answer == null ? i18n.calendarAnswerOpen : calendarAnswerLabel(i18n, answer!),
          style: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// The date with its details and, for members of the team, the answer
Future<void> showCalendarDateSheet(BuildContext context, CalendarDate date) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => CalendarDateSheet(date: date),
    );

class CalendarDateSheet extends ConsumerStatefulWidget {
  final CalendarDate date;

  const CalendarDateSheet({super.key, required this.date});

  @override
  ConsumerState<CalendarDateSheet> createState() => _CalendarDateSheetState();
}

class _CalendarDateSheetState extends ConsumerState<CalendarDateSheet> {
  CalendarAnswer? _answer;
  late String _reason;
  late final TextEditingController _note;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _answer = widget.date.answer;
    _reason = widget.date.reason;
    _note = TextEditingController(text: widget.date.replyNote);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final answer = _answer;
    if (answer == null) {
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final failed = AppLocalizations.of(context).calendarReplyFailed;
    try {
      await ref.read(calendarReplierProvider)(widget.date, answer, _reason, _note.text.trim());
      ref.invalidate(upcomingCalendarProvider);
      navigator.pop();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final date = widget.date;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final color = calendarKindColors[date.kind] ?? calendarKindColors['other']!;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            date.kindLabel.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(date.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            '${DateFormat.yMMMMEEEEd(locale).format(date.date)} · ${calendarTimeLabel(i18n, date)}',
            style: theme.textTheme.bodyMedium,
          ),
          if (date.location.isNotEmpty || date.team != null)
            Text(
              [if (date.location.isNotEmpty) date.location, ?date.team].join(' · '),
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          if (date.repeats)
            Text(
              i18n.calendarRepeats,
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          if (date.note.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(date.note, style: theme.textTheme.bodyMedium),
          ],
          if (date.mayReply) ...[
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<CalendarAnswer>(
                key: const ValueKey('calendar-answer'),
                emptySelectionAllowed: true,
                showSelectedIcon: false,
                segments: [
                  for (final answer in CalendarAnswer.values)
                    ButtonSegment(value: answer, label: Text(calendarAnswerLabel(i18n, answer))),
                ],
                selected: {?_answer},
                onSelectionChanged: (selected) =>
                    setState(() => _answer = selected.isEmpty ? null : selected.first),
              ),
            ),
            if (_answer != null && _answer != CalendarAnswer.yes) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const ValueKey('calendar-reason'),
                initialValue: calendarReasons.contains(_reason) ? _reason : '',
                decoration: InputDecoration(labelText: i18n.calendarReason),
                items: [
                  for (final reason in calendarReasons)
                    DropdownMenuItem(value: reason, child: Text(calendarReasonLabel(i18n, reason))),
                ],
                onChanged: (value) => setState(() => _reason = value ?? ''),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('calendar-reply-note'),
              controller: _note,
              maxLength: 200,
              decoration: InputDecoration(labelText: i18n.calendarReplyNote),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('calendar-reply-save'),
                onPressed: _answer == null || _saving ? null : _save,
                child: Text(i18n.calendarSave),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
