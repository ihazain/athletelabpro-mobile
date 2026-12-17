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
import 'package:wger/core/date.dart';
import 'package:wger/core/formatting/formatting.dart';
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/widgets/async_value_widget.dart';
import 'package:wger/core/widgets/core.dart';
import 'package:wger/core/widgets/dashboard/widgets/nothing_found.dart';
import 'package:wger/core/widgets/error.dart';
import 'package:wger/features/routines/models/day_data.dart';
import 'package:wger/features/routines/models/routine.dart';
import 'package:wger/features/routines/providers/routines_notifier.dart';
import 'package:wger/features/routines/screens/gym_mode.dart';
import 'package:wger/features/routines/screens/routine_screen.dart';
import 'package:wger/features/routines/widgets/forms/routine.dart';
import 'package:wger/features/teams/role.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

class DashboardRoutineWidget extends ConsumerStatefulWidget {
  const DashboardRoutineWidget();

  @override
  _DashboardRoutineWidgetState createState() => _DashboardRoutineWidgetState();
}

class _DashboardRoutineWidgetState extends ConsumerState<DashboardRoutineWidget> {
  var _showDetail = false;

  /// Renders the dashboard card shell so loading / error / empty / data
  /// states all share the same outline (icon + title) instead of the card
  /// hopping around. The trailing widget changes per state.
  Widget _shell(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Widget trailing,
    Widget? child,
  }) {
    return Card(
      child: Column(
        children: [
          ListTile(
            title: Text(title, style: Theme.of(context).textTheme.headlineSmall),
            subtitle: Text(subtitle),
            leading: Icon(
              Icons.fitness_center,
              color: Theme.of(context).textTheme.headlineSmall!.color,
            ),
            trailing: trailing,
          ),
          ?child,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = localizedDate(context);
    final i18n = AppLocalizations.of(context);

    final asyncState = ref.watch(routinesRiverpodProvider);
    final isOnline = ref.watch(networkStatusProvider);

    // Auto-hydrate the current routine once it appears in the sparse list
    //
    // Gate the watch on the routine's own `isHydrated` flag (which lives on the
    // keep-alive routines provider and survives remounts) so a completed load
    // never re-fires. While offline the structure fetch is unavailable, so it
    // is skipped. A reconnect re-runs build and starts the load.
    final currentRoutine = asyncState.value?.currentRoutine;
    final currentId = currentRoutine?.id;
    final hydration = isOnline && currentId != null && !currentRoutine!.isHydrated
        ? ref.watch(routineHydrationProvider(currentId))
        : null;

    return AsyncValueWidget<RoutinesState>(
      value: asyncState,
      loggerName: 'DashboardRoutineWidget',
      loading: _shell(
        context,
        title: i18n.labelWorkoutPlan,
        subtitle: '',
        trailing: const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      errorBuilder: (e, st) => _shell(
        context,
        title: i18n.labelWorkoutPlan,
        subtitle: i18n.anErrorOccurred,
        trailing: const Icon(Icons.error_outline, color: Colors.red),
        child: StreamErrorIndicator(e, stacktrace: st),
      ),
      data: (state) {
        final routine = state.currentRoutine;

        // Offline and never fetched: the structure is unavailable, so lock
        // the detail UI instead of showing an empty block.
        final detailsLocked = routine != null && !isOnline && !routine.isHydrated;

        if (routine == null) {
          return _shell(
            context,
            title: i18n.labelWorkoutPlan,
            subtitle: '',
            trailing: const SizedBox(),
            // Athletes get their programs from their coaches
            child: ref.watch(mayShapeAppProvider)
                ? NothingFound(i18n.noRoutines, i18n.newRoutine, RoutineForm(Routine.empty()))
                : NothingFound(i18n.dashboardNoProgramAthlete),
          );
        }

        final isHydrating = hydration?.isLoading ?? false;

        return Card(
          child: Column(
            children: [
              ListTile(
                dense: true,
                title: Text(routine.name, style: Theme.of(context).textTheme.titleLarge),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${dateFormat.format(routine.start)} - ${dateFormat.format(routine.end)}',
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        key: const ValueKey('program-progress'),
                        value: programProgress(routine.start, routine.end, DateTime.now()),
                        minHeight: 4,
                      ),
                    ),
                  ],
                ),
                leading: Icon(
                  Icons.fitness_center,
                  color: Theme.of(context).textTheme.headlineSmall!.color,
                ),
                trailing: isHydrating
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : detailsLocked
                    ? Icon(Icons.cloud_off, color: Theme.of(context).colorScheme.outline)
                    : Tooltip(
                        message: i18n.toggleDetails,
                        child: _showDetail
                            ? const Icon(Icons.info)
                            : const Icon(Icons.info_outline),
                      ),
                // The toggle is meaningless while the day data is still
                // loading or unavailable offline, so disable the tap then.
                onTap: isHydrating || detailsLocked
                    ? null
                    : () {
                        setState(() {
                          _showDetail = !_showDetail;
                        });
                      },
              ),
              if (isHydrating)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (!detailsLocked)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: DetailContentWidget(
                    routine.dayDataCurrentIterationFiltered,
                    _showDetail,
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  TextButton(
                    onPressed: detailsLocked
                        ? null
                        : () {
                            Navigator.of(context).pushNamed(
                              RoutineScreen.routeName,
                              arguments: routine.id,
                            );
                          },
                    child: Text(i18n.goToDetailPage),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Share of the program's days that have passed, 0 before its start and 1 after its end
double programProgress(DateTime start, DateTime end, DateTime today) {
  final first = DateTime(start.year, start.month, start.day);
  final last = DateTime(end.year, end.month, end.day);
  final day = DateTime(today.year, today.month, today.day);
  // Calendar days counted as UTC midnights, so a DST switch neither adds nor drops one
  int days(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  final total = days(first, last) + 1;
  final elapsed = days(first, day) + 1;
  return (elapsed / total).clamp(0.0, 1.0);
}

class DetailContentWidget extends StatelessWidget {
  final List<DayData> dayDataList;
  final bool showDetail;

  const DetailContentWidget(this.dayDataList, this.showDetail, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ...dayDataList.where((dayData) => dayData.day != null).map((dayData) {
          final isRest = dayData.day == null || dayData.day!.isRest;
          final isToday = dayData.date.isSameDayAs(DateTime.now());
          final theme = Theme.of(context);
          return Column(
            children: [
              Container(
                key: ValueKey('program-day-${dayData.day!.id}-${dayData.iteration}'),
                width: double.infinity,
                constraints: BoxConstraints(minHeight: isRest ? 30 : 40),
                padding: const EdgeInsets.only(left: 10),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: isToday ? theme.colorScheme.primary : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isRest ? AppLocalizations.of(context).restDay : dayData.day!.nameWithType,
                        style: isRest
                            ? theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              )
                            : theme.textTheme.titleSmall?.copyWith(
                                color: isToday ? theme.colorScheme.primary : null,
                              ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!isRest && dayData.day!.description.isNotEmpty)
                      Expanded(
                        child: MutedText(
                          dayData.day!.description,
                          textAlign: TextAlign.right,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (isRest)
                      Icon(Icons.hotel, size: 16, color: theme.colorScheme.onSurfaceVariant)
                    else
                      IconButton(
                        tooltip: AppLocalizations.of(context).gymMode,
                        icon: const Icon(Icons.play_arrow),
                        visualDensity: VisualDensity.compact,
                        iconSize: 22,
                        color: theme.colorScheme.primary,
                        onPressed: () {
                          Navigator.of(context).pushNamed(
                            GymModeScreen.routeName,
                            arguments: GymModeArguments(
                              dayData.day!.routineId,
                              dayData.day!.id!,
                              dayData.iteration,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
              ...dayData.slots.map(
                (slotData) => SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...slotData.setConfigs.map(
                        (s) => showDetail
                            ? Column(
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.exercise
                                            .getTranslation(
                                              Localizations.localeOf(context).languageCode,
                                            )
                                            .name,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: MutedText(
                                          s.textRepr,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              )
                            : Container(),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
            ],
          );
        }),
      ],
    );
  }
}
