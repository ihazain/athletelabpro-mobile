/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c)  2026 wger Team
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
import 'package:wger/core/network/wger_base.dart';
import 'package:wger/core/visualization_tokens.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// A unit of a team today and how many of its athletes trained
class CoachUnit {
  final String name;
  final int athletes;
  final int trained;

  const CoachUnit({required this.name, required this.athletes, required this.trained});

  factory CoachUnit.fromJson(Map<String, dynamic> json) => CoachUnit(
    name: json['name'] as String,
    athletes: json['athletes'] as int,
    trained: json['trained'] as int,
  );
}

/// An athlete a coach should look at: no training of a running program for a week, or a
/// warning from the journal they share
class CoachAttention {
  final int id;
  final String name;
  final bool noTraining;

  const CoachAttention({required this.id, required this.name, required this.noTraining});

  factory CoachAttention.fromJson(Map<String, dynamic> json) => CoachAttention(
    id: json['id'] as int,
    name: json['name'] as String,
    noTraining: json['reason'] == 'no_training',
  );
}

/// A team of the coach today
class CoachTeam {
  final int id;
  final String name;
  final int athletes;
  final int trainedWeek;
  final List<CoachUnit> units;
  final List<CoachAttention> attention;

  const CoachTeam({
    required this.id,
    required this.name,
    required this.athletes,
    required this.trainedWeek,
    required this.units,
    required this.attention,
  });

  int get trainedToday => units.fold(0, (sum, unit) => sum + unit.trained);

  int get plannedToday => units.fold(0, (sum, unit) => sum + unit.athletes);

  factory CoachTeam.fromJson(Map<String, dynamic> json) => CoachTeam(
    id: json['id'] as int,
    name: json['name'] as String,
    athletes: json['athletes'] as int,
    trainedWeek: json['trained_week'] as int,
    units: [
      for (final unit in json['units_today'] as List)
        CoachUnit.fromJson(unit as Map<String, dynamic>),
    ],
    attention: [
      for (final row in json['attention'] as List)
        CoachAttention.fromJson(row as Map<String, dynamic>),
    ],
  );
}

/// Riverpod retries a failed provider by itself; offline that is a request every few
/// seconds. The teams load again when Home is opened.
Duration? _noRetry(int count, Object error) => null;

/// The coach's teams of today, from the server (coach-today). Athletes get a refusal there,
/// so for them the list stays empty and the coach view hidden.
final coachTodayProvider = FutureProvider.autoDispose<List<CoachTeam>>(retry: _noRetry, (
  ref,
) async {
  try {
    final base = ref.read(wgerBaseProvider);
    final data = await base.fetch(base.makeUrl('coach-today'));
    if (data is! Map || data['teams'] is! List) {
      return const [];
    }
    return [
      for (final team in data['teams'] as List) CoachTeam.fromJson(team as Map<String, dynamic>),
    ];
  } catch (_) {
    return const [];
  }
});

/// The coach's teams at the top of Home: per team who trained today and who needs a look.
/// Hidden for athletes and without a connection.
class CoachTodayCard extends ConsumerWidget {
  const CoachTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teams = ref.watch(coachTodayProvider).value ?? const <CoachTeam>[];
    if (teams.isEmpty) {
      return const SizedBox.shrink();
    }
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      key: const ValueKey('dashboard-coach-today'),
      padding: const EdgeInsets.fromLTRB(agendaInset, 8, agendaInset, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            i18n.coachTeamsTitle.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          for (final team in teams)
            _TeamRow(
              team: team,
              onTap: () => Navigator.of(context).pushNamed(
                CoachTodayScreen.routeName,
                arguments: team.id,
              ),
            ),
        ],
      ),
    );
  }
}

class _TeamRow extends StatelessWidget {
  final CoachTeam team;
  final VoidCallback onTap;

  const _TeamRow({required this.team, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = team.plannedToday == 0
        ? i18n.coachNoUnitToday
        : i18n.coachTrainedToday(team.trainedToday, team.plannedToday);
    return InkWell(
      key: ValueKey('coach-team-${team.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(team.name, style: theme.textTheme.titleMedium),
                  Text(
                    today,
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (team.attention.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 18, color: VizColors.takeCare),
                    const SizedBox(width: 4),
                    Text(
                      '${team.attention.length}',
                      semanticsLabel: i18n.coachAttention(team.attention.length),
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// One team of the coach today: its units with how many trained, and who needs attention
class CoachTodayScreen extends ConsumerWidget {
  static const routeName = '/coach-today';

  const CoachTodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final teamId = ModalRoute.of(context)?.settings.arguments as int?;
    final teams = ref.watch(coachTodayProvider).value ?? const <CoachTeam>[];
    final team = teams.where((t) => t.id == teamId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(team?.name ?? i18n.coachTeamsTitle)),
      body: team == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Text(
                  i18n.coachTrainedWeek(team.trainedWeek, team.athletes),
                  style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                _Heading(i18n.coachTodayHeading),
                if (team.units.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(i18n.coachNoUnitToday),
                  ),
                for (final unit in team.units)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(unit.name, style: theme.textTheme.titleMedium)),
                            Text(i18n.coachTrainedToday(unit.trained, unit.athletes)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            minHeight: 6,
                            value: unit.athletes == 0 ? 0 : unit.trained / unit.athletes,
                            color: vizCategorical(0),
                            backgroundColor: scheme.surfaceContainerHighest,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                _Heading(i18n.coachAttention(team.attention.length)),
                if (team.attention.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(i18n.coachAllFine),
                  ),
                for (final athlete in team.attention)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: scheme.surfaceContainerHighest,
                      child: Text(athlete.name.isEmpty ? '?' : athlete.name[0].toUpperCase()),
                    ),
                    title: Text(athlete.name),
                    subtitle: Text(
                      athlete.noTraining ? i18n.coachNoTrainingWeek : i18n.coachJournalWarning,
                    ),
                    trailing: const Icon(Icons.error_outline, color: VizColors.takeCare),
                  ),
              ],
            ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text.toUpperCase(),
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
