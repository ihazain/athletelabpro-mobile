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

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/snackbar.dart';
import 'package:wger/features/exercises/models/exercise.dart';
import 'package:wger/features/exercises/widgets/exercise_info_sheet.dart';
import 'package:wger/features/routines/models/log.dart';
import 'package:wger/features/routines/models/repetition_unit.dart';
import 'package:wger/features/routines/models/set_config_data.dart';
import 'package:wger/features/routines/models/weight_unit.dart';
import 'package:wger/features/routines/providers/gym_log_notifier.dart';
import 'package:wger/features/routines/providers/gym_state.dart';
import 'package:wger/features/routines/providers/gym_state_notifier.dart';
import 'package:wger/features/routines/providers/plate_weights.dart';
import 'package:wger/features/routines/validators.dart';
import 'package:wger/features/routines/widgets/forms/ruler.dart';
import 'package:wger/features/routines/widgets/gym_mode/elapsed_time.dart';
import 'package:wger/features/routines/widgets/gym_mode/exercise_timeline.dart';
import 'package:wger/features/routines/widgets/gym_mode/workout_menu.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// One exercise of the workout in the player: its letter and block colour and its sets
class PlayerExercise {
  final String key;
  final String label;
  final int block;
  final Exercise exercise;

  /// The log pages of the gym state, one per set, in order
  final List<SlotPageEntry> sets;

  const PlayerExercise({
    required this.key,
    required this.label,
    required this.block,
    required this.exercise,
    required this.sets,
  });

  Color get color => blockColors[block % blockColors.length];
}

/// The exercises of the gym state in order: one block per slot, a superset's exercises
/// numbered (A1, A2) like on the start page
List<PlayerExercise> playerExercises(GymModeState state) {
  final result = <PlayerExercise>[];
  var block = 0;
  for (final page in state.pages) {
    final logs = page.slotPages
        .where((p) => p.type == SlotPageType.log && p.setConfigData != null)
        .toList();
    if (logs.isEmpty) {
      continue;
    }
    final byExercise = <int, List<SlotPageEntry>>{};
    for (final slotPage in logs) {
      byExercise.putIfAbsent(slotPage.setConfigData!.exerciseId, () => []).add(slotPage);
    }
    final letter = String.fromCharCode('A'.codeUnitAt(0) + block % 26);
    for (final (number, entry) in byExercise.entries.indexed) {
      result.add(
        PlayerExercise(
          key: '${page.key}-${entry.key}',
          label: byExercise.length > 1 ? '$letter${number + 1}' : letter,
          block: block,
          exercise: entry.value.first.setConfigData!.exercise,
          sets: entry.value,
        ),
      );
    }
    block++;
  }
  return result;
}

/// Page of the player in the PageView of the timeline (start, player, session, summary)
const timelinePlayerPage = 1;

/// The planned values of one set: "8 × 80 kg", without the number of sets
String plannedLine(SlotPageEntry set) {
  final config = set.setConfigData!;
  final short = config.textReprShort;
  return short == null || short.isEmpty ? config.textReprWithType : short;
}

/// The whole workout on one page: the exercises as a timeline, the current one open with
/// its sets to tick off, the rest as a floating pill. It drives the same gym state as the
/// page-by-page player, so saving, rest times and the workout notification are the same.
class WorkoutPlayer extends ConsumerStatefulWidget {
  final PageController controller;

  const WorkoutPlayer(this.controller, {super.key});

  @override
  ConsumerState<WorkoutPlayer> createState() => _WorkoutPlayerState();
}

class _WorkoutPlayerState extends ConsumerState<WorkoutPlayer> {
  /// An exercise opened by a tap, besides the one with the current set
  String? _opened;

  /// The rest end an alert was given for, so each rest alerts once
  DateTime? _alertedFor;

  /// The page the player moved on from, so it moves only once per page
  int? _movedFrom;

  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _restSlot(ref.read(gymStateProvider)) != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    _scrollTimer?.cancel();
    super.dispose();
  }

  SlotPageEntry? _restSlot(GymModeState state) {
    final current = state.getSlotEntryPageByIndex();
    return current?.type == SlotPageType.timer ? current : null;
  }

  /// The start page or an exercise overview is current: the player has no place for
  /// them, it goes on to the next set
  void _moveToASet(GymModeState state) {
    final current = state.getSlotEntryPageByIndex();
    final onASet = current != null && current.type != SlotPageType.exerciseOverview;
    if (onASet || _movedFrom == state.currentPage) {
      return;
    }
    final next = state.getNextLogPage(state.currentPage);
    if (next == null) {
      return;
    }
    _movedFrom = state.currentPage;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(gymStateProvider.notifier).setCurrentPage(next.pageIndex);
      }
    });
  }

  void _select(SlotPageEntry set) {
    setState(() => _opened = null);
    ref.read(gymStateProvider.notifier).setCurrentPage(set.pageIndex);
  }

  Future<void> _logCurrent(AppLocalizations i18n) async {
    final log = ref.read(gymLogProvider);
    if (log == null) {
      return;
    }
    final error = validateWorkoutLogCrossField(
      repetitions: log.repetitions,
      weight: log.weight,
      i18n: i18n,
    );
    if (error != null) {
      showSnackbar(context, error);
      return;
    }
    HapticFeedback.lightImpact();
    await ref.read(gymStateProvider.notifier).logCurrentSet();
  }

  Future<void> _logPlanned(SlotPageEntry set, Log values, AppLocalizations i18n) async {
    final error = validateWorkoutLogCrossField(
      repetitions: values.repetitions,
      weight: values.weight,
      i18n: i18n,
    );
    if (error != null) {
      showSnackbar(context, error);
      return;
    }
    HapticFeedback.lightImpact();
    final logged = await ref
        .read(gymStateProvider.notifier)
        .logPlannedSet(set.key, valuesFrom: values);
    if (!logged && mounted) {
      _select(set);
    }
  }

  /// Keys of the set rows, to scroll the set that is up next into view
  final _setKeys = <String, GlobalKey>{};

  /// The set the list was last scrolled to
  String? _scrolledTo;

  Timer? _scrollTimer;

  /// Brings the set to log next into view after a set was logged or a rest skipped,
  /// also when it is in the next exercise
  void _followFocus(SlotPageEntry? focus) {
    if (focus == null || focus.key == _scrolledTo) {
      return;
    }
    _scrolledTo = focus.key;
    // After the tile opened (AnimatedSize), so the row has its place; cancelled with the
    // player
    _scrollTimer?.cancel();
    _scrollTimer = Timer(const Duration(milliseconds: 240), () {
      final rowContext = _setKeys[focus.key]?.currentContext;
      if (mounted && rowContext != null && rowContext.mounted) {
        Scrollable.ensureVisible(
          rowContext,
          alignment: 0.2,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(gymStateProvider);
    _moveToASet(state);

    final exercises = playerExercises(state);
    final current = state.getSlotEntryPageByIndex();
    final rest = _restSlot(state);
    // The set to log next: the current one, or during a rest the one after it
    final focus = current?.type == SlotPageType.log
        ? current
        : (rest != null ? state.getNextLogPage(state.currentPage) : null);
    _followFocus(focus);
    final total = exercises.fold<int>(0, (n, e) => n + e.sets.length);
    final done = exercises.fold<int>(
      0,
      (n, e) => n + e.sets.where((s) => state.progressOf(s.key).done).length,
    );
    final day = state.dayDataDisplay.day;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  day?.name.isNotEmpty == true ? day!.name : i18n.todaysWorkout,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (state.showWorkoutDuration) const ElapsedWorkoutTimer(),
              IconButton(
                key: const ValueKey('player-menu'),
                icon: const Icon(Icons.more_vert),
                tooltip: i18n.jumpTo,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => WorkoutMenuDialog(widget.controller),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    key: const ValueKey('player-progress'),
                    value: total == 0 ? 0 : done / total,
                    minHeight: 5,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('$done/$total', style: theme.textTheme.labelMedium),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              for (final (index, exercise) in exercises.indexed)
                _ExerciseTile(
                  key: ValueKey('player-exercise-${exercise.label}'),
                  exercise: exercise,
                  first: index == 0,
                  last: index == exercises.length - 1,
                  open: exercise.key == _opened || exercise.sets.contains(focus),
                  state: state,
                  focus: focus,
                  rest: rest != null,
                  onToggle: () => setState(
                    () => _opened = _opened == exercise.key ? null : exercise.key,
                  ),
                  onSelect: _select,
                  onLog: () => _logCurrent(i18n),
                  onLogPlanned: (set, values) => _logPlanned(set, values, i18n),
                  keyOf: (set) => _setKeys.putIfAbsent(set.key, GlobalKey.new),
                ),
            ],
          ),
        ),
        if (rest != null) _RestPill(slot: rest, state: state, onAlert: _alertOnce),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('player-finish'),
              onPressed: () => widget.controller.nextPage(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
              ),
              child: Text(i18n.playerFinish),
            ),
          ),
        ),
      ],
    );
  }

  void _alertOnce(DateTime end) {
    if (_alertedFor == end) {
      return;
    }
    _alertedFor = end;
    if (ref.read(gymStateProvider).alertOnCountdownEnd) {
      HapticFeedback.vibrate();
      SystemSound.play(SystemSoundType.alert);
    }
  }
}

class _ExerciseTile extends ConsumerWidget {
  final PlayerExercise exercise;
  final bool first;
  final bool last;
  final bool open;
  final GymModeState state;
  final SlotPageEntry? focus;
  final bool rest;
  final VoidCallback onToggle;
  final ValueChanged<SlotPageEntry> onSelect;
  final VoidCallback onLog;
  final void Function(SlotPageEntry, Log) onLogPlanned;

  /// The key of a set row, so the player can scroll to it
  final Key Function(SlotPageEntry) keyOf;

  const _ExerciseTile({
    required this.exercise,
    required this.first,
    required this.last,
    required this.open,
    required this.state,
    required this.focus,
    required this.rest,
    required this.onToggle,
    required this.onSelect,
    required this.onLog,
    required this.onLogPlanned,
    required this.keyOf,
    super.key,
  });

  static const double ring = 36;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final done = exercise.sets.where((s) => state.progressOf(s.key).done).length;
    final complete = done == exercise.sets.length;
    final line = theme.colorScheme.outlineVariant;

    // The line of the timeline runs behind the rings, through the whole height of the
    // tile (a Stack, so opening a tile can animate its height)
    return Stack(
      children: [
        if (!(first && last))
          Positioned(
            left: (ring + 4) / 2 - 1,
            width: 2,
            top: first ? ring / 2 : 0,
            bottom: last ? null : 0,
            height: last ? ring / 2 : null,
            child: ColoredBox(color: line),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: ring + 4,
              child: Center(
                child: Container(
                  width: ring,
                  height: ring,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: complete ? exercise.color : theme.colorScheme.surface,
                    border: Border.all(color: exercise.color, width: 2.5),
                  ),
                  child: complete
                      ? const Icon(Icons.check, size: 18, color: Colors.white)
                      : Text(
                          exercise.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: exercise.color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onToggle,
                      child: SizedBox(
                        height: ring,
                        child: Row(
                          children: [
                            // The name shows the exercise's details, the rest of the
                            // line opens and closes its sets
                            // The name takes the room, so the count sits at the edge in
                            // every row
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: ExerciseInfoName(
                                  exercise.exercise,
                                  maxLines: 1,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: complete ? theme.colorScheme.onSurfaceVariant : null,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              '$done/${exercise.sets.length}',
                              key: ValueKey('player-count-${exercise.label}'),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: complete
                                    ? exercise.color
                                    : theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Icon(open ? Icons.expand_less : Icons.expand_more, size: 20),
                          ],
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      alignment: Alignment.topCenter,
                      child: open
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (number, set) in exercise.sets.indexed)
                                  _SetRow(
                                    key: keyOf(set),
                                    number: number + 1,
                                    set: set,
                                    color: exercise.color,
                                    logged: state.progressOf(set.key).loggedEntry,
                                    done: state.progressOf(set.key).done,
                                    editing: set == focus && !rest,
                                    upNext: set == focus && rest,
                                    draft: set == focus && rest
                                        ? Log.fromSetConfigData(
                                            set.setConfigData!,
                                            routineId: state.routine.id,
                                            iteration: state.iteration,
                                          )
                                        : null,
                                    onSelect: () => onSelect(set),
                                    onLog: onLog,
                                    onLogPlanned: (values) => onLogPlanned(set, values),
                                  ),
                              ],
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SetRow extends ConsumerWidget {
  final int number;
  final SlotPageEntry set;
  final Color color;
  final Log? logged;
  final bool done;

  /// The current set, with the inputs
  final bool editing;

  /// The set after the running rest, to log with its own draft while the rest runs
  final bool upNext;

  /// The planned values of the set, for logging it during the rest
  final Log? draft;
  final VoidCallback onSelect;
  final VoidCallback onLog;
  final ValueChanged<Log> onLogPlanned;

  const _SetRow({
    required this.number,
    required this.set,
    required this.color,
    required this.logged,
    required this.done,
    required this.editing,
    required this.upNext,
    required this.draft,
    required this.onSelect,
    required this.onLog,
    required this.onLogPlanned,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final i18n = AppLocalizations.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    final badge = Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? color : null,
        border: Border.all(color: done ? color : theme.colorScheme.outline, width: 1.5),
      ),
      child: done
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : Text('$number', style: theme.textTheme.labelSmall),
    );

    if (editing) {
      final log = ref.watch(gymLogProvider);
      if (log == null) {
        return const SizedBox.shrink();
      }
      final notifier = ref.read(gymLogProvider.notifier);
      return _SetEditor(
        badge: badge,
        planned: plannedLine(set),
        color: color,
        config: set.setConfigData!,
        log: log,
        repsKey: const ValueKey('player-reps'),
        weightKey: const ValueKey('player-weight'),
        submitKey: const ValueKey('player-log'),
        submitLabel: done ? i18n.save : i18n.workoutNotificationLogSet,
        onReps: notifier.setRepetitions,
        onWeight: (value) {
          notifier.setWeight(value);
          ref.read(plateCalculatorProvider.notifier).setWeight(value);
        },
        onRepsUnit: notifier.setRepetitionUnit,
        onWeightUnit: notifier.setWeightUnit,
        onSubmit: onLog,
      );
    }

    if (upNext && draft != null) {
      return _UpNextEditor(
        badge: badge,
        planned: plannedLine(set),
        color: color,
        config: set.setConfigData!,
        draft: draft!,
        submitLabel: i18n.workoutNotificationLogSet,
        onSubmit: onLogPlanned,
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
        child: Row(
          children: [
            badge,
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                done && logged != null ? logged!.repTextNoNl(context) : plannedLine(set),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: done ? null : muted,
                  fontWeight: done ? FontWeight.w600 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The inputs of a set: weight and repetitions on rulers, a wide tick to log it
class _SetEditor extends StatelessWidget {
  final Widget badge;
  final String planned;
  final Color color;
  final SetConfigData config;
  final Log log;
  final Key repsKey;
  final Key weightKey;
  final Key submitKey;
  final String submitLabel;
  final ValueChanged<num> onReps;
  final ValueChanged<num> onWeight;
  final ValueChanged<RepetitionUnit> onRepsUnit;
  final ValueChanged<WeightUnit> onWeightUnit;
  final VoidCallback onSubmit;

  const _SetEditor({
    required this.badge,
    required this.planned,
    required this.color,
    required this.config,
    required this.log,
    required this.repsKey,
    required this.weightKey,
    required this.submitKey,
    required this.submitLabel,
    required this.onReps,
    required this.onWeight,
    required this.onRepsUnit,
    required this.onWeightUnit,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    // One compact row: the number of the set, weight and repetitions on their rulers,
    // the round tick
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      // Badge and tick on the rulers' pointer line, not on the middle of ruler plus unit
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: rulerScaleHeight,
            child: Padding(
              padding: const EdgeInsets.only(left: 10, right: 12),
              child: Center(child: badge),
            ),
          ),
          Expanded(
            child: WeightRuler(
              key: weightKey,
              axis: Axis.vertical,
              value: log.weight,
              // Kilogram by kilogram, whatever the plan rounds to (a rounding of e.g. 56
              // would make the ruler leap)
              step: 1,
              unit: log.weightUnitObj,
              onChanged: onWeight,
              onUnitChanged: onWeightUnit,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: RepsRuler(
              key: repsKey,
              axis: Axis.vertical,
              value: log.repetitions,
              step: config.repetitionsRounding,
              unit: log.repetitionsUnitObj,
              onChanged: onReps,
              onUnitChanged: onRepsUnit,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: rulerScaleHeight,
            child: Center(
              child: Tooltip(
                message: submitLabel,
                child: Material(
                  key: submitKey,
                  color: color,
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onSubmit,
                    child: const SizedBox.square(
                      dimension: 46,
                      child: Icon(Icons.check, color: Colors.white, size: 26),
                    ),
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

/// The set after the running rest, with its own draft: logged with the values on the
/// rulers while the rest runs
class _UpNextEditor extends StatefulWidget {
  final Widget badge;
  final String planned;
  final Color color;
  final SetConfigData config;
  final Log draft;
  final String submitLabel;
  final ValueChanged<Log> onSubmit;

  const _UpNextEditor({
    required this.badge,
    required this.planned,
    required this.color,
    required this.config,
    required this.draft,
    required this.submitLabel,
    required this.onSubmit,
  });

  @override
  State<_UpNextEditor> createState() => _UpNextEditorState();
}

class _UpNextEditorState extends State<_UpNextEditor> {
  late Log _draft = widget.draft;

  @override
  Widget build(BuildContext context) {
    return _SetEditor(
      badge: widget.badge,
      planned: widget.planned,
      color: widget.color,
      config: widget.config,
      log: _draft,
      repsKey: const ValueKey('player-next-reps'),
      weightKey: const ValueKey('player-next-weight'),
      submitKey: const ValueKey('player-log-planned'),
      submitLabel: widget.submitLabel,
      onReps: (value) => setState(() => _draft = _draft.copyWith(repetitions: value)),
      onWeight: (value) => setState(() => _draft = _draft.copyWith(weight: value)),
      onRepsUnit: (unit) => setState(() => _draft = _draft.copyWith(repetitionsUnitObj: unit)),
      onWeightUnit: (unit) => setState(() => _draft = _draft.copyWith(weightUnitObj: unit)),
      onSubmit: () => widget.onSubmit(_draft),
    );
  }
}

/// The rest between two sets as a floating glass pill: the time left (or passed, for a
/// rest without a set duration), +15 s and skip
class _RestPill extends ConsumerWidget {
  final SlotPageEntry slot;
  final GymModeState state;
  final ValueChanged<DateTime> onAlert;

  const _RestPill({required this.slot, required this.state, required this.onAlert});

  static const extra = Duration(seconds: 15);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final i18n = AppLocalizations.of(context);
    final notifier = ref.read(gymStateProvider.notifier);
    final now = clock.now();
    final duration = state.restDurationFor(slot);
    final started = state.progressOf(slot.key).timerStartedAt ?? now;
    final end = duration == null ? null : started.add(duration);
    final shown = end == null
        ? now.difference(started)
        : (end.isAfter(now) ? end.difference(now) : Duration.zero);
    if (end != null && !end.isAfter(now)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onAlert(end));
    }
    final progress = duration == null || duration.inSeconds == 0
        ? null
        : 1 - shown.inSeconds / duration.inSeconds;
    final over = end != null && !end.isAfter(now);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Container(
        key: const ValueKey('player-rest'),
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.92),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(Icons.timer_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  over ? i18n.workoutNotificationRestOver : i18n.restTime,
                  style: theme.textTheme.labelSmall,
                ),
                Text(
                  ElapsedWorkoutTimer.format(shown),
                  key: const ValueKey('player-rest-time'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            if (progress != null)
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(value: progress.clamp(0, 1), minHeight: 5),
                ),
              )
            else
              const Spacer(),
            if (end != null)
              TextButton(
                key: const ValueKey('player-rest-extend'),
                onPressed: () => notifier.extendRest(extra),
                child: Text(i18n.workoutNotificationExtendRest(extra.inSeconds)),
              ),
            FilledButton.tonal(
              key: const ValueKey('player-rest-skip'),
              onPressed: notifier.skipRest,
              child: Text(i18n.workoutNotificationSkipRest),
            ),
          ],
        ),
      ),
    );
  }
}
