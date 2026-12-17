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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/formatting/formatting.dart';
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/widgets/async_value_widget.dart';
import 'package:wger/core/widgets/confirm_delete_dialog.dart';
import 'package:wger/core/widgets/text_prompt.dart';
import 'package:wger/features/routines/models/routine.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/routines_notifier.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/features/routines/screens/routine_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// The routines sorted for the overview: the running programs first, then the coming
/// ones, the plans, and the finished programs last
class RoutineSections {
  final List<Routine> running;
  final List<Routine> upcoming;
  final List<Routine> plans;
  final List<Routine> past;

  const RoutineSections({
    required this.running,
    required this.upcoming,
    required this.plans,
    required this.past,
  });

  factory RoutineSections.of(List<Routine> routines, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
    final programs = routines.where((r) => !r.isTemplate).toList();
    return RoutineSections(
      running:
          programs
              .where((r) => !day(r.start).isAfter(today) && !day(r.end).isBefore(today))
              .toList()
            ..sort((a, b) => a.end.compareTo(b.end)),
      upcoming: programs.where((r) => day(r.start).isAfter(today)).toList()
        ..sort((a, b) => a.start.compareTo(b.start)),
      plans: routines.where((r) => r.isTemplate).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      past: programs.where((r) => day(r.end).isBefore(today)).toList()
        ..sort((a, b) => b.end.compareTo(a.end)),
    );
  }
}

/// Week of a running program and its number of weeks, counted from its start
(int, int) programWeek(Routine routine, DateTime now) {
  final start = DateTime(routine.start.year, routine.start.month, routine.start.day);
  final end = DateTime(routine.end.year, routine.end.month, routine.end.day);
  final today = DateTime(now.year, now.month, now.day);
  final weeks = (end.difference(start).inDays ~/ 7) + 1;
  final week = (today.difference(start).inDays ~/ 7) + 1;
  return (week.clamp(1, weeks), weeks);
}

/// What the training of a running program adds up to, for the overview
class ProgramStats {
  /// Sessions of the program in the week from Monday
  final int sessionsThisWeek;

  /// Logged sets of the program in the last seven days
  final int setsLastWeek;

  /// Sessions of the program since its start
  final int sessionsTotal;

  /// Days since the last session of the program, null without one
  final int? daysSinceLast;

  const ProgramStats({
    required this.sessionsThisWeek,
    required this.setsLastWeek,
    required this.sessionsTotal,
    required this.daysSinceLast,
  });

  factory ProgramStats.of(Routine routine, List<WorkoutSession> sessions, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - DateTime.monday));
    final weekAgo = today.subtract(const Duration(days: 6));
    DateTime dayOf(WorkoutSession session) {
      final start = session.datetimeStart.toLocal();
      return DateTime(start.year, start.month, start.day);
    }

    final own = sessions
        .where((session) => session.routineId == routine.id && !dayOf(session).isAfter(today))
        .toList();
    final last = own.isEmpty ? null : own.map(dayOf).reduce((a, b) => a.isAfter(b) ? a : b);
    return ProgramStats(
      sessionsThisWeek: own.where((session) => !dayOf(session).isBefore(monday)).length,
      setsLastWeek: own
          .where((session) => !dayOf(session).isBefore(weekAgo))
          .fold(0, (sum, session) => sum + session.logs.length),
      sessionsTotal: own.length,
      daysSinceLast: last == null ? null : today.difference(last).inDays,
    );
  }
}

class RoutinesList extends ConsumerStatefulWidget {
  /// For tests: the moment that counts as now
  final DateTime? now;

  const RoutinesList({this.now});

  @override
  ConsumerState<RoutinesList> createState() => _RoutinesListState();
}

class _RoutinesListState extends ConsumerState<RoutinesList> {
  int? _loadingRoutine;

  Future<void> _open(Routine routine, bool isOnline) async {
    final routineId = routine.id!;
    if (isOnline) {
      setState(() => _loadingRoutine = routineId);
      try {
        await ref.read(routinesRiverpodProvider.notifier).fetchAndSetRoutineFull(routineId);
      } finally {
        if (mounted) {
          setState(() => _loadingRoutine = null);
        }
      }
    }
    if (mounted) {
      Navigator.of(context).pushNamed(RoutineScreen.routeName, arguments: routineId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final routinesAsync = ref.watch(routinesRiverpodProvider);
    final isOnline = ref.watch(networkStatusProvider);
    final now = widget.now ?? DateTime.now();
    final sessions = ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[];

    return AsyncValueWidget<RoutinesState>(
      value: routinesAsync,
      loggerName: 'RoutinesList',
      data: (state) {
        if (state.routines.isEmpty) {
          return const TextPrompt();
        }
        final sections = RoutineSections.of(state.routines, now);

        Widget row(Routine routine, {bool muted = false}) => _RoutineRow(
          key: ValueKey('routine-${routine.id}'),
          routine: routine,
          muted: muted,
          canOpen: isOnline || routine.isHydrated,
          loading: _loadingRoutine == routine.id,
          onOpen: () => _open(routine, isOnline),
        );

        return ListView(
          // The floating nav bar lies over the end of the list
          padding: EdgeInsets.fromLTRB(14, 0, 14, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            if (sections.running.isNotEmpty) ...[
              _SectionTitle(i18n.routinesRunning, key: const ValueKey('routines-running')),
              _StatsStrip(
                key: const ValueKey('routines-stats'),
                routine: sections.running.first,
                sessions: sessions,
                now: now,
              ),
              for (final routine in sections.running)
                _RunningCard(
                  key: ValueKey('routine-running-${routine.id}'),
                  routine: routine,
                  now: now,
                  canOpen: isOnline || routine.isHydrated,
                  loading: _loadingRoutine == routine.id,
                  onOpen: () => _open(routine, isOnline),
                ),
            ],
            if (sections.upcoming.isNotEmpty) ...[
              _SectionTitle(i18n.routinesUpcoming, key: const ValueKey('routines-upcoming')),
              for (final routine in sections.upcoming) row(routine),
            ],
            if (sections.plans.isNotEmpty) ...[
              _SectionTitle(i18n.routinesPlans, key: const ValueKey('routines-plans')),
              for (final routine in sections.plans) row(routine),
            ],
            if (sections.past.isNotEmpty) ...[
              _SectionTitle(i18n.routinesPast, key: const ValueKey('routines-past')),
              for (final routine in sections.past) row(routine, muted: true),
            ],
          ],
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

/// Numbers of the running program worth a look every day, as four tiles
class _StatsStrip extends StatelessWidget {
  final Routine routine;
  final List<WorkoutSession> sessions;
  final DateTime now;

  const _StatsStrip({
    required this.routine,
    required this.sessions,
    required this.now,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final stats = ProgramStats.of(routine, sessions, now);
    void details() => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _SessionsSheet(routine: routine, sessions: sessions, now: now),
    );
    final last = switch (stats.daysSinceLast) {
      null => '–',
      0 => i18n.today,
      final days => i18n.routinesDaysAgo(days),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          _StatTile(
            key: const ValueKey('routines-stat-week'),
            onTap: details,
            icon: Icons.event_available_outlined,
            value: '${stats.sessionsThisWeek}',
            label: i18n.routinesStatWeek,
          ),
          _StatTile(
            onTap: details,
            icon: Icons.fitness_center,
            value: '${stats.setsLastWeek}',
            label: i18n.routinesStatSets,
          ),
          _StatTile(
            onTap: details,
            icon: Icons.local_fire_department_outlined,
            value: '${stats.sessionsTotal}',
            label: i18n.routinesStatTotal,
          ),
          _StatTile(
            onTap: details,
            icon: Icons.history,
            value: last,
            label: i18n.routinesStatLast,
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;

  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Column(
                children: [
                  Icon(icon, size: 18, color: scheme.primary),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sessions of the running program, newest first, with their number of sets
class _SessionsSheet extends StatelessWidget {
  final Routine routine;
  final List<WorkoutSession> sessions;
  final DateTime now;

  const _SessionsSheet({required this.routine, required this.sessions, required this.now});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dateFormat = localizedDate(context);
    final stats = ProgramStats.of(routine, sessions, now);
    final own = sessions.where((session) => session.routineId == routine.id).toList()
      ..sort((a, b) => b.datetimeStart.compareTo(a.datetimeStart));
    final (week, weeks) = programWeek(routine, now);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: ListView(
          key: const ValueKey('routines-sessions-sheet'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(
              routine.name,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              i18n.routinesWeekOf(week, weeks),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${stats.sessionsThisWeek} ${i18n.routinesStatWeek} · '
              '${stats.setsLastWeek} ${i18n.routinesStatSets} · '
              '${stats.sessionsTotal} ${i18n.routinesStatTotal}',
              style: theme.textTheme.bodyMedium,
            ),
            const Divider(height: 24),
            if (own.isEmpty)
              Text(i18n.routinesNoSessions, style: theme.textTheme.bodyMedium)
            else
              for (final session in own)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(dateFormat.format(session.datetimeStart.toLocal())),
                  trailing: Text(i18n.routinesSets(session.logs.length)),
                ),
          ],
        ),
      ),
    );
  }
}

/// The program running now, large on top: its week of all weeks and the dates
class _RunningCard extends StatelessWidget {
  final Routine routine;
  final DateTime now;
  final bool canOpen;
  final bool loading;
  final VoidCallback onOpen;

  const _RunningCard({
    required this.routine,
    required this.now,
    required this.canOpen,
    required this.loading,
    required this.onOpen,
    super.key,
  });

  static const blue = Color(0xff3c83f6);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final i18n = AppLocalizations.of(context);
    final dateFormat = localizedDate(context);
    final (week, weeks) = programWeek(routine, now);

    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;

    // The look of the athlete status on Home: a plain card with a fine edge, a small
    // title in capitals, the name large and the progress in a tile
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: programCardShape(scheme),
      child: InkWell(
        onTap: canOpen && !loading ? onOpen : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      i18n.routinesNow.toUpperCase(),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: muted,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  if (!canOpen) Icon(Icons.cloud_off, size: 18, color: muted),
                  SizedBox.square(
                    dimension: 40,
                    child: Center(
                      child: loading
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(Icons.chevron_right, color: muted),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  routine.name,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          i18n.routinesWeekOf(week, weeks),
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: week / weeks,
                              minHeight: 6,
                              color: blue,
                              backgroundColor: blue.withValues(alpha: 0.15),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${dateFormat.format(routine.start)} - ${dateFormat.format(routine.end)}',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The rounded card with a fine edge of the athlete status on Home, for the programs
ShapeBorder programCardShape(ColorScheme scheme) => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(18),
  side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
);

/// A program or a plan as a row: an icon for its kind, the name, the dates
class _RoutineRow extends ConsumerWidget {
  final Routine routine;
  final bool muted;
  final bool canOpen;
  final bool loading;
  final VoidCallback onOpen;

  const _RoutineRow({
    required this.routine,
    required this.muted,
    required this.canOpen,
    required this.loading,
    required this.onOpen,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dateFormat = localizedDate(context);
    final i18n = AppLocalizations.of(context);

    // The card of the athlete status on Home, like the running program above
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: muted ? null : scheme.surfaceContainerLow,
      shape: programCardShape(scheme),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        enabled: canOpen,
        onTap: canOpen ? onOpen : null,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: muted ? 0.06 : 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            routine.isTemplate ? Icons.layers_outlined : Icons.calendar_month_outlined,
            size: 20,
            color: muted ? scheme.onSurfaceVariant : scheme.primary,
          ),
        ),
        title: Text(
          routine.name,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: muted ? scheme.onSurfaceVariant : null,
          ),
        ),
        // A plan has no dates of its own, only its length
        subtitle: Text(
          routine.isTemplate
              ? i18n.chartRangeWeeks(programWeek(routine, routine.start).$2)
              : '${dateFormat.format(routine.start)} - ${dateFormat.format(routine.end)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!canOpen) const Icon(Icons.cloud_off, size: 18),
            if (loading)
              const IconButton(icon: CircularProgressIndicator(), onPressed: null)
            else
              IconButton(
                icon: Icon(Icons.delete, size: 20, color: scheme.onSurfaceVariant),
                tooltip: i18n.delete,
                onPressed: () => showConfirmDeleteDialog(
                  context,
                  itemName: routine.name,
                  onConfirm: () =>
                      ref.read(routinesRiverpodProvider.notifier).deleteRoutine(routine.id!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
