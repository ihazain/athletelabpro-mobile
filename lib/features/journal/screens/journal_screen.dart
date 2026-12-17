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
import 'package:wger/core/widgets/share_toggle.dart';
import 'package:wger/features/journal/models/journal_entry.dart';
import 'package:wger/features/journal/providers/journal_repository.dart';
import 'package:wger/features/journal/providers/journal_settings.dart';
import 'package:wger/features/journal/screens/journal_review_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/theme/theme.dart';

/// The journal as one continuous page, like a Logseq journal: today on top, then every
/// earlier day with an entry. Each line of a note is a bullet, indented lines nest.
/// Tapping a day edits it in place; the calendar jumps to any day.
class JournalScreen extends StatelessWidget {
  static const routeName = '/journal';

  const JournalScreen();

  @override
  Widget build(BuildContext context) => const JournalPage();
}

/// Today as the calendar day of the device, in the UTC midnight form of the date column
DateTime journalToday([DateTime? now]) {
  final local = now ?? DateTime.now();
  return DateTime.utc(local.year, local.month, local.day);
}

/// Name and colour of the ratings, in the order of `journalRatingValues`: the morning
/// check-in first, then the evening
List<(String, Color, int? Function(JournalEntry))> journalRatings(AppLocalizations i18n) => [
  (i18n.journalMood, const Color(0xff3c83f6), (e) => e.mood),
  (i18n.journalEnergy, const Color(0xfff59e0b), (e) => e.energy),
  (i18n.journalSleep, const Color(0xff7c5cd6), (e) => e.sleep),
  (i18n.journalSoreness, const Color(0xffe5484d), (e) => e.soreness),
  (i18n.journalStress, const Color(0xffd6409f), (e) => e.stress),
  (i18n.journalEveningMood, const Color(0xff3c83f6), (e) => e.eveningMood),
  (i18n.journalEveningEnergy, const Color(0xfff59e0b), (e) => e.eveningEnergy),
  (i18n.journalStrain, const Color(0xff12a594), (e) => e.strain),
];

/// The two check-ins of a day
enum JournalCheckIn { morning, evening }

/// Hours of sleep as text: 7 or 7.5
String journalHours(double hours) =>
    hours == hours.roundToDouble() ? hours.toStringAsFixed(0) : hours.toStringAsFixed(1);

class JournalPage extends ConsumerStatefulWidget {
  /// For tests: the day that counts as today, with its time of day as now
  final DateTime? today;

  const JournalPage({this.today, super.key});

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  /// The entry being edited: its id, or the date of a new entry
  String? _editing;

  /// The check-in the editor opens with, null for both
  JournalCheckIn? _checkIn;

  /// A day picked in the calendar: shown also without an entry, and scrolled to
  DateTime? _focus;

  /// The buttons of the top bar show after a tap on the title, like on Today in Focus
  bool _showTools = false;

  final _dayKeys = <DateTime, GlobalKey>{};

  DateTime get _today => journalToday(widget.today);

  /// The check-in that is due now: the morning one until the afternoon
  JournalCheckIn get _dueCheckIn =>
      (widget.today ?? DateTime.now()).hour >= JournalEntry.eveningFromHour
      ? JournalCheckIn.evening
      : JournalCheckIn.morning;

  void _edit(JournalEntry entry, [JournalCheckIn? checkIn]) => setState(() {
    _editing = _keyOf(entry);
    _checkIn = checkIn ?? (entry.date == _today ? _dueCheckIn : null);
  });

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _focus ?? _today,
      firstDate: DateTime(2000),
      lastDate: _today,
    );
    if (picked == null || !mounted) {
      return;
    }
    final day = DateTime.utc(picked.year, picked.month, picked.day);
    setState(() {
      _focus = day;
      _editing = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final dayContext = _dayKeys[day]?.currentContext;
      if (dayContext != null) {
        Scrollable.ensureVisible(dayContext, duration: const Duration(milliseconds: 300));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final entries = ref.watch(journalEntriesProvider).value ?? const <JournalEntry>[];
    final showRatings = ref.watch(journalShowRatingsProvider);
    final today = _today;

    // Today always first, also without an entry, then the other days newest first
    final days = <DateTime, List<JournalEntry>>{today: []};
    if (_focus != null) {
      days[_focus!] = [];
    }
    for (final entry in entries) {
      days.putIfAbsent(entry.date, () => []).add(entry);
    }
    final dates = days.keys.toList()..sort((a, b) => b.compareTo(a));

    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        // As slim as the bar of Today in Focus
        toolbarHeight: 52,
        centerTitle: true,
        titleSpacing: 0,
        title: Tooltip(
          message: _showTools ? i18n.appBarHideActions : i18n.appBarShowActions,
          child: InkWell(
            key: const ValueKey('journal-title'),
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _showTools = !_showTools),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    i18n.journal,
                    style: theme.appBarTheme.titleTextStyle,
                  ),
                  AnimatedRotation(
                    turns: _showTools ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(Icons.expand_more, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          if (_showTools) ...[
            IconButton(
              key: const ValueKey('journal-toggle-ratings'),
              icon: Icon(showRatings ? Icons.bar_chart : Icons.bar_chart_outlined),
              tooltip: showRatings ? i18n.journalHideRatings : i18n.journalShowRatings,
              isSelected: showRatings,
              onPressed: () => ref.read(journalShowRatingsProvider.notifier).toggle(),
            ),
            IconButton(
              key: const ValueKey('journal-review'),
              icon: const Icon(Icons.insights_outlined),
              tooltip: i18n.journalReview,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => JournalReviewScreen(today: widget.today)),
              ),
            ),
            IconButton(
              key: const ValueKey('journal-jump'),
              icon: const Icon(Icons.calendar_month_outlined),
              tooltip: i18n.journalJumpToDate,
              onPressed: _pickDate,
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        // The floating nav bar lies over the end of the page
        padding: EdgeInsets.fromLTRB(24, 4, 24, 40 + MediaQuery.paddingOf(context).bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, date) in dates.indexed) ...[
                  // A heading where a new month starts, for the overview
                  if (index == 0 ||
                      dates[index - 1].month != date.month ||
                      dates[index - 1].year != date.year)
                    _MonthHeading(date: date),
                  _JournalDay(
                    key: _dayKeys.putIfAbsent(date, GlobalKey.new),
                    date: date,
                    isToday: date == today,
                    isFocused: date == _focus,
                    shared: days[date]!.any((entry) => entry.shared),
                    // Anywhere on the day opens it, unless it is open already
                    onTap:
                        days[date]!.any((e) => _editing == _keyOf(e)) ||
                            (days[date]!.isEmpty && _editing == _keyOf(JournalEntry(date: date)))
                        ? null
                        : () => _edit(
                            days[date]!.isEmpty ? JournalEntry(date: date) : days[date]!.first,
                          ),
                    children: [
                      for (final entry
                          in days[date]!.isEmpty ? [JournalEntry(date: date)] : days[date]!)
                        if (_editing == _keyOf(entry))
                          JournalEditor(
                            key: ValueKey('journal-editor-${_keyOf(entry)}'),
                            entry: entry,
                            checkIn: _checkIn,
                            onDone: (changed) async {
                              setState(() => _editing = null);
                              await ref.read(journalRepositoryProvider).save(changed);
                            },
                          )
                        else
                          _JournalEntryView(
                            entry: entry,
                            showRatings: showRatings,
                            prompt: date == today || date == _focus,
                            isToday: date == today,
                            onTap: () => _edit(entry),
                            onCheckIn: (checkIn) => _edit(entry, checkIn),
                          ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _keyOf(JournalEntry entry) => entry.id ?? 'new-${entry.date.toIso8601String()}';
}

/// The name of the month above its first day
class _MonthHeading extends StatelessWidget {
  final DateTime date;

  const _MonthHeading({required this.date});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();

    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 4, left: 4),
      child: Text(
        DateFormat.yMMMM(locale).format(date).toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

/// One day: the date on one line (day number, weekday, month), the entries below it,
/// a thin line to the next day
class _JournalDay extends StatelessWidget {
  /// How far the entries sit in from the date line
  static const indent = 24.0;

  final DateTime date;
  final bool isToday;
  final bool isFocused;

  /// A day shared with the coaches carries a tag at the end of its date line
  final bool shared;
  final List<Widget> children;

  /// Opens the day; the whole area of the day reacts, without a visible change
  final VoidCallback? onTap;

  const _JournalDay({
    this.onTap,
    required this.date,
    required this.isToday,
    required this.isFocused,
    required this.children,
    this.shared = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toString();
    final i18n = AppLocalizations.of(context);
    final highlighted = isToday || isFocused;

    return Semantics(
      key: ValueKey('journal-day-${DateFormat('yyyy-MM-dd').format(date)}'),
      label: isToday
          ? '${i18n.today}, ${DateFormat.yMMMMEEEEd(locale).format(date)}'
          : DateFormat.yMMMMEEEEd(locale).format(date),
      container: true,
      child: GestureDetector(
        key: const ValueKey('journal-day-tap'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${date.day}',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: highlighted ? scheme.primary : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    DateFormat.EEEE(locale).format(date),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 6),
                  // Expanded, not Flexible: it takes all the room left, so the shared tag
                  // sits at the same right edge on every day
                  Expanded(
                    child: Text(
                      DateFormat.MMMM(locale).format(date),
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  if (isToday) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        i18n.today,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  if (shared) ...[
                    const SizedBox(width: 8),
                    Tooltip(
                      message: i18n.journalSharedWithCoach,
                      child: Container(
                        key: const ValueKey('journal-shared-mark'),
                        padding: const EdgeInsets.fromLTRB(7, 3, 9, 3),
                        decoration: BoxDecoration(
                          color: wgerPrimaryButtonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.people_alt_outlined,
                              size: 13,
                              color: wgerPrimaryButtonColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              i18n.journalSharedTag,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: wgerPrimaryButtonColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              // The entries one step in under the date, like the children of a block
              Padding(
                padding: const EdgeInsets.only(left: indent),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.5)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A day as it reads: the ratings as bars, then the bullets of the note
class _JournalEntryView extends StatelessWidget {
  final JournalEntry entry;
  final bool showRatings;

  /// Whether an empty day invites to write (today and a day picked in the calendar)
  final bool prompt;

  /// Today shows the two check-ins with whether they are done
  final bool isToday;
  final VoidCallback onTap;
  final ValueChanged<JournalCheckIn> onCheckIn;

  const _JournalEntryView({
    required this.entry,
    required this.showRatings,
    required this.prompt,
    required this.isToday,
    required this.onTap,
    required this.onCheckIn,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final i18n = AppLocalizations.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final ratings = journalRatings(i18n).where((r) => r.$3(entry) != null).toList();

    return InkWell(
      key: ValueKey('journal-entry-${entry.id ?? 'new'}'),
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entry.isEmpty && prompt)
              Text(
                i18n.journalTodayEmpty,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            if (isToday)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                // Both check-ins on one line, also with a large font
                child: Row(
                  children: [
                    Flexible(
                      child: _CheckInChip(
                        key: const ValueKey('journal-checkin-morning'),
                        label: i18n.journalMorningShort,
                        icon: Icons.wb_sunny_outlined,
                        done: entry.hasMorning,
                        onTap: () => onCheckIn(JournalCheckIn.morning),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: _CheckInChip(
                        key: const ValueKey('journal-checkin-evening'),
                        label: i18n.journalEveningShort,
                        icon: Icons.nightlight_outlined,
                        done: entry.hasEvening,
                        onTap: () => onCheckIn(JournalCheckIn.evening),
                      ),
                    ),
                  ],
                ),
              ),
            if (showRatings && entry.sleepHours != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  i18n.journalSleepHoursValue(journalHours(entry.sleepHours!)),
                  key: const ValueKey('journal-sleep-hours-shown'),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            if (showRatings && ratings.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  children: [
                    for (final (label, color, read) in ratings)
                      JournalRatingBar(label: label, color: color, value: read(entry)!.toDouble()),
                  ],
                ),
              ),
            for (final block in entry.blocks)
              Padding(
                padding: EdgeInsets.only(left: block.level * 20.0, top: 3, bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // As wide as the shared mark's icon, so dot and icon share one axis
                    Container(
                      width: 16,
                      margin: const EdgeInsets.only(top: 9, right: 6),
                      alignment: Alignment.center,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: block.level == 0 ? muted : null,
                          border: block.level == 0 ? null : Border.all(color: muted, width: 1.2),
                        ),
                      ),
                    ),
                    Expanded(child: Text(block.text, style: theme.textTheme.bodyLarge)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A rating (or the average of several) as a bar of the scale 1 to 5
class JournalRatingBar extends StatelessWidget {
  final String label;
  final Color color;
  final double value;

  const JournalRatingBar({
    required this.label,
    required this.color,
    required this.value,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            child: Text(label, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value / JournalEntry.scaleMax,
                minHeight: 7,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(shown, textAlign: TextAlign.end, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

/// One of the two check-ins of today: a tick once it has a value
class _CheckInChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool done;
  final VoidCallback onTap;

  const _CheckInChip({
    required this.label,
    required this.icon,
    required this.done,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ActionChip(
      avatar: Icon(
        done ? Icons.check_circle : icon,
        size: 15,
        color: done ? scheme.primary : scheme.onSurfaceVariant,
      ),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      labelStyle: theme.textTheme.labelSmall,
      labelPadding: const EdgeInsets.only(left: 2, right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onPressed: onTap,
    );
  }
}

/// Editing a day in place: the note (one bullet per line, indent to nest), the check-in
/// of the morning and the one of the evening
class JournalEditor extends StatefulWidget {
  final JournalEntry entry;

  /// The check-in that starts unfolded, null unfolds both
  final JournalCheckIn? checkIn;
  final ValueChanged<JournalEntry> onDone;

  const JournalEditor({required this.entry, required this.onDone, this.checkIn, super.key});

  @override
  State<JournalEditor> createState() => _JournalEditorState();
}

class _JournalEditorState extends State<JournalEditor> {
  late final TextEditingController _note = TextEditingController(text: widget.entry.note);
  late final FocusNode _focus = FocusNode();
  late int? _mood = widget.entry.mood;
  late int? _energy = widget.entry.energy;
  late int? _sleep = widget.entry.sleep;
  late int? _soreness = widget.entry.soreness;
  late int? _stress = widget.entry.stress;
  late double? _sleepHours = widget.entry.sleepHours;
  late int? _eveningMood = widget.entry.eveningMood;
  late int? _eveningEnergy = widget.entry.eveningEnergy;
  late int? _strain = widget.entry.strain;
  late bool _shared = widget.entry.shared;
  late bool _morningOpen = widget.checkIn != JournalCheckIn.evening;
  late bool _eveningOpen = widget.checkIn != JournalCheckIn.morning;

  /// The first tap on a step starts from a usual night
  static const _usualSleep = 7.5;
  static const _sleepStep = 0.5;

  void _stepSleep(double step) => setState(() {
    final current = _sleepHours;
    _sleepHours = current == null
        ? _usualSleep
        : (current + step).clamp(0, JournalEntry.sleepHoursMax).toDouble();
  });

  @override
  void dispose() {
    _note.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _shift({required bool outdent}) {
    final offset = _note.selection.isValid ? _note.selection.baseOffset : _note.text.length;
    final (text, cursor) = JournalBlock.shiftLine(_note.text, offset, outdent: outdent);
    _note.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor),
    );
    _focus.requestFocus();
  }

  JournalEntry _result({bool clear = false}) => JournalEntry(
    id: widget.entry.id,
    date: widget.entry.date,
    note: clear ? '' : _note.text.trimRight(),
    mood: clear ? null : _mood,
    energy: clear ? null : _energy,
    sleep: clear ? null : _sleep,
    soreness: clear ? null : _soreness,
    stress: clear ? null : _stress,
    sleepHours: clear ? null : _sleepHours,
    eveningMood: clear ? null : _eveningMood,
    eveningEnergy: clear ? null : _eveningEnergy,
    strain: clear ? null : _strain,
    shared: !clear && _shared,
  );

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _NoteBox(
            tools: [
              _NoteTool(
                key: const ValueKey('journal-outdent'),
                icon: Icons.format_indent_decrease,
                tooltip: i18n.journalOutdent,
                onPressed: () => _shift(outdent: true),
              ),
              _NoteTool(
                key: const ValueKey('journal-indent'),
                icon: Icons.format_indent_increase,
                tooltip: i18n.journalIndent,
                onPressed: () => _shift(outdent: false),
              ),
            ],
            child: TextField(
              key: const ValueKey('journal-note'),
              controller: _note,
              focusNode: _focus,
              autofocus: true,
              minLines: 3,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.55),
              cursorColor: wgerPrimaryButtonColor,
              decoration: InputDecoration(
                hintText: i18n.journalNoteHint,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.fromLTRB(14, 6, 8, 8),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _CheckInSection(
            key: const ValueKey('journal-section-morning'),
            title: i18n.journalMorning,
            help: i18n.journalMorningHelp,
            icon: Icons.wb_sunny_outlined,
            open: _morningOpen,
            onToggle: () => setState(() => _morningOpen = !_morningOpen),
            children: [
              Row(
                children: [
                  SizedBox(width: 110, child: Text(i18n.journalSleepHours)),
                  IconButton(
                    key: const ValueKey('journal-sleep-hours-minus'),
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => _stepSleep(-_sleepStep),
                  ),
                  InkWell(
                    key: const ValueKey('journal-sleep-hours'),
                    borderRadius: BorderRadius.circular(8),
                    // A tap on the value clears it
                    onTap: () => setState(() => _sleepHours = null),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Text(_sleepHours == null ? '–' : '${journalHours(_sleepHours!)} h'),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('journal-sleep-hours-plus'),
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () => _stepSleep(_sleepStep),
                  ),
                ],
              ),
              _RatingRow(i18n.journalSleep, _sleep, (v) => setState(() => _sleep = v)),
              _RatingRow(i18n.journalEnergy, _energy, (v) => setState(() => _energy = v)),
              _RatingRow(i18n.journalSoreness, _soreness, (v) => setState(() => _soreness = v)),
              _RatingRow(i18n.journalStress, _stress, (v) => setState(() => _stress = v)),
              _RatingRow(i18n.journalMood, _mood, (v) => setState(() => _mood = v)),
            ],
          ),
          _CheckInSection(
            key: const ValueKey('journal-section-evening'),
            title: i18n.journalEvening,
            help: i18n.journalEveningHelp,
            icon: Icons.nightlight_outlined,
            open: _eveningOpen,
            onToggle: () => setState(() => _eveningOpen = !_eveningOpen),
            children: [
              _RatingRow(
                i18n.journalMood,
                _eveningMood,
                (v) => setState(() => _eveningMood = v),
                keyPrefix: 'evening-',
              ),
              _RatingRow(
                i18n.journalEnergy,
                _eveningEnergy,
                (v) => setState(() => _eveningEnergy = v),
                keyPrefix: 'evening-',
              ),
              _RatingRow(i18n.journalStrain, _strain, (v) => setState(() => _strain = v)),
            ],
          ),
          const SizedBox(height: 8),
          // Delete, share and done as one row of icons and the button
          Row(
            children: [
              if (widget.entry.id != null)
                TextButton.icon(
                  key: const ValueKey('journal-delete'),
                  style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                  onPressed: () => widget.onDone(_result(clear: true)),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(i18n.delete),
                ),
              const Spacer(),
              ShareIconToggle(
                key: const ValueKey('journal-share'),
                label: i18n.journalShareShort,
                tooltip: i18n.journalShareWithCoach,
                value: _shared,
                onChanged: (value) => setState(() => _shared = value),
              ),
              const SizedBox(width: 10),
              FilledButton(
                key: const ValueKey('journal-done'),
                onPressed: () => widget.onDone(_result()),
                child: Text(i18n.done),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A check-in of the editor: its heading folds the questions away
class _CheckInSection extends StatelessWidget {
  final String title;
  final String help;
  final IconData icon;
  final bool open;
  final VoidCallback onToggle;
  final List<Widget> children;

  const _CheckInSection({
    required this.title,
    required this.help,
    required this.icon,
    required this.open,
    required this.onToggle,
    required this.children,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(icon, size: 18, color: muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(open ? Icons.expand_less : Icons.expand_more, size: 20, color: muted),
              ],
            ),
          ),
        ),
        if (open) ...[
          Text(help, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
          const SizedBox(height: 4),
          ...children,
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}

/// A rating of 1 to 5 as dots; tapping the chosen dot again clears it
class _RatingRow extends StatelessWidget {
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;

  /// Tells apart the keys of two rows with the same label
  final String keyPrefix;

  const _RatingRow(this.label, this.value, this.onChanged, {this.keyPrefix = ''});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label)),
          for (var step = 1; step <= JournalEntry.scaleMax; step++)
            Semantics(
              button: true,
              selected: value == step,
              label: '$label $step',
              excludeSemantics: true,
              child: InkResponse(
                key: ValueKey('journal-rating-$keyPrefix$label-$step'),
                radius: 20,
                onTap: () => onChanged(value == step ? null : step),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: value != null && step <= value! ? scheme.primary : null,
                      border: Border.all(color: scheme.primary, width: 1.5),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The note as a writing surface on the page: no box, a soft line on the left that turns
/// blue while writing, the tools for indenting small under it on a hairline
class _NoteBox extends StatefulWidget {
  final Widget child;
  final List<Widget> tools;

  const _NoteBox({required this.child, required this.tools});

  @override
  State<_NoteBox> createState() => _NoteBoxState();
}

class _NoteBoxState extends State<_NoteBox> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Focus(
      skipTraversal: true,
      canRequestFocus: false,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: AnimatedContainer(
        key: const ValueKey('journal-note-box'),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        // The line runs through the middle of the check-in icons below it
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.only(left: 2),
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: _focused ? wgerPrimaryButtonColor : scheme.outlineVariant,
              width: 2,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            widget.child,
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 0, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.5)),
                  ),
                  ...widget.tools,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteTool extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _NoteTool({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 18),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      padding: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      onPressed: onPressed,
    );
  }
}
