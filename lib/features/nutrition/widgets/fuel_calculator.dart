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
import 'package:wger/core/visualization_tokens.dart';
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/core/widgets/rolling_number.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/journal/models/meal_note.dart';
import 'package:wger/features/journal/providers/meal_repository.dart';
import 'package:wger/features/journal/screens/journal_screen.dart';
import 'package:wger/features/measurements/models/unit_conversion.dart';
import 'package:wger/features/measurements/providers/body_weight_provider.dart';
import 'package:wger/features/measurements/widgets/body_weight_quick_card.dart';
import 'package:wger/features/nutrition/models/fuel_calculator.dart';
import 'package:wger/features/nutrition/providers/nutrition_notifier.dart';
import 'package:wger/features/routines/models/session.dart';
import 'package:wger/features/routines/providers/workout_session_notifier.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/theme/theme.dart';

/// Opens the fuel calculator, as a pill on the Nutrition tab
class FuelCalculatorButton extends StatelessWidget {
  const FuelCalculatorButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Center(
        child: Material(
          color: VizColors.categorical.first.withValues(alpha: 0.12),
          shape: const StadiumBorder(),
          child: InkWell(
            key: const ValueKey('fuel-open'),
            customBorder: const StadiumBorder(),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const FuelCalculatorScreen())),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bolt_rounded, size: 20, color: VizColors.categorical.first),
                  const SizedBox(width: 6),
                  Text(
                    AppLocalizations.of(context).fuelTitle,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: VizColors.categorical.first,
                    ),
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

/// Which part of the day the calculator shows
enum FuelPhase { before, during, after, day }

/// What to eat and drink before, during or after a session, or over the whole day. One part
/// at a time, its numbers large on top, the few inputs below; what was eaten today counts.
class FuelCalculatorScreen extends ConsumerStatefulWidget {
  /// For tests: the day that counts as today
  final DateTime? today;

  const FuelCalculatorScreen({this.today, super.key});

  @override
  ConsumerState<FuelCalculatorScreen> createState() => _FuelCalculatorScreenState();
}

class _FuelCalculatorScreenState extends ConsumerState<FuelCalculatorScreen> {
  PageController? _pages;
  FuelPhase? _phase;
  double? _weight;
  FuelSport? _sport;
  int? _minutes;
  FuelIntensity _intensity = FuelIntensity.moderate;
  FuelGoal _goal = FuelGoal.performance;
  FuelIntensity _load = FuelIntensity.moderate;
  double _before = 2;
  double _after = 0.5;

  static const _durations = [30, 45, 60, 75, 90, 120, 150, 180, 240, 300];

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  void _go(FuelPhase phase) {
    setState(() => _phase = phase);
    _pages?.animateToPage(
      phase.index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final locale = Localizations.localeOf(context).toString();
    final now = widget.today ?? DateTime.now();

    // Today's session fills in the minutes and opens on "after", the last weighing the weight
    final zone = ref.watch(userProfileProvider).value?.timeZone;
    final day = DateTime(now.year, now.month, now.day);
    final sessions = [
      for (final session in ref.watch(workoutSessionProvider).value ?? const <WorkoutSession>[])
        if (session.localDayIn(zone) == day) session,
    ];
    final trainedMinutes = sessions.fold<int>(0, (sum, s) => sum + (s.duration?.inMinutes ?? 0));
    final category = ref.watch(bodyWeightCategoryOnlyProvider).value;
    final latest = category == null
        ? null
        : ref.watch(latestBodyWeightProvider(category.id!)).value;
    final weight = _weight ?? latest?.valueIn('kg', categoryUnit: category!.unit) ?? 75.0;
    final phase = _phase ?? (sessions.isNotEmpty ? FuelPhase.after : FuelPhase.before);
    _pages ??= PageController(initialPage: phase.index);
    final sport = _sport ?? FuelSport.gym;
    final minutes = _minutes ?? (trainedMinutes >= 15 ? (trainedMinutes / 15).round() * 15 : 60);

    // The day on its own: no session, only goal and the usual load
    final day0 = dailyNeeds(weight: weight, load: _load, goal: _goal);
    final plan = fuelPlan(
      weight: weight,
      sport: sport,
      minutes: minutes,
      intensity: _intensity,
      goal: _goal,
      timing: _before,
      afterHours: _after,
    );

    // Eaten today: the diary of the plan, the rough meals for the calories
    final logged = ref.watch(nutritionProvider).value?.currentPlan?.loggedNutritionalValuesToday;
    final meals =
        ref.watch(mealsOfDayProvider(journalToday(widget.today))).value ?? const <MealNote>[];
    final mealKcal = meals.fold<int>(0, (sum, meal) => sum + (meal.calories ?? 0));
    final eatenKcal = [logged?.energy.round() ?? 0, mealKcal].reduce((a, b) => a > b ? a : b);
    final number = NumberFormat('#,##0', locale);
    const colors = VizColors.categorical;

    String phaseLabel(FuelPhase value) => switch (value) {
      FuelPhase.before => i18n.fuelBefore,
      FuelPhase.during => i18n.fuelDuringShort,
      FuelPhase.after => i18n.fuelAfter,
      FuelPhase.day => i18n.fuelDay,
    };
    String hoursLabel(double h) => h < 1 ? '30 min' : (h >= 3 ? '3+ h' : '${h.round()} h');
    String intensityLabel(FuelIntensity value) => switch (value) {
      FuelIntensity.easy => i18n.fuelEasy,
      FuelIntensity.moderate => i18n.fuelModerate,
      FuelIntensity.hard => i18n.fuelHard,
      FuelIntensity.veryHard => i18n.fuelVeryHard,
    };
    String goalLabel(FuelGoal value) => switch (value) {
      FuelGoal.performance => i18n.fuelPerformance,
      FuelGoal.muscleGain => i18n.fuelMuscleGain,
      FuelGoal.fatLoss => i18n.fuelFatLoss,
      FuelGoal.maintenance => i18n.fuelMaintenance,
    };

    // One page per part: its amounts as rings, large
    Widget page(FuelPhase part) {
      final window = switch (part) {
        FuelPhase.before => plan.before,
        FuelPhase.during => plan.during,
        FuelPhase.after => plan.after,
        FuelPhase.day => FuelWindow(carbs: day0.carbs, protein: day0.protein, fluid: day0.fluid),
      };
      final isDay = part == FuelPhase.day;
      final note = switch (part) {
        FuelPhase.before => i18n.fuelBeforeWhen(hoursLabel(_before)),
        FuelPhase.during => [
          i18n.fuelDuring,
          if (window.sodium > 0) i18n.fuelSodium(window.sodium),
        ].join(' · '),
        FuelPhase.after => i18n.fuelAfterWhen(hoursLabel(_after)),
        FuelPhase.day =>
          eatenKcal > 0
              ? '${number.format(day0.kcal)} ${i18n.kcal} · ${i18n.fuelLeft(number.format((day0.kcal - eatenKcal).clamp(0, day0.kcal)))}'
              : '${number.format(day0.kcal)} ${i18n.kcal}',
      };
      return Column(
        key: ValueKey('fuel-page-${part.name}'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Amount(
                  value: window.carbs,
                  unit: 'g',
                  label: i18n.fuelCarbs,
                  key: ValueKey('fuel-carbs-${part.name}'),
                  color: colors[0],
                  eaten: isDay ? logged?.carbohydrates.round() : null,
                ),
              ),
              Expanded(
                child: _Amount(
                  value: window.protein,
                  unit: 'g',
                  label: i18n.fuelProtein,
                  key: ValueKey('fuel-protein-${part.name}'),
                  color: colors[1],
                  eaten: isDay ? logged?.protein.round() : null,
                ),
              ),
              if (isDay)
                Expanded(
                  child: _Amount(
                    value: day0.fat,
                    unit: 'g',
                    label: i18n.fuelFat,
                    key: ValueKey('fuel-fat-${part.name}'),
                    color: colors[2],
                    eaten: logged?.fat.round(),
                  ),
                ),
              Expanded(
                child: _Amount(
                  value: window.fluid,
                  unit: 'ml',
                  label: i18n.fuelFluid,
                  key: ValueKey('fuel-fluid-${part.name}'),
                  color: colors[3],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            note,
            key: ValueKey('fuel-note-${part.name}'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              color: muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    Widget timingRow(bool before) {
      final current = before ? _before : _after;
      final label = before ? i18n.fuelHowLongBefore : i18n.fuelHowLongAfter;
      return _OptionRow(
        key: ValueKey(before ? 'fuel-option-before' : 'fuel-option-after'),
        icon: Icons.schedule,
        label: label,
        value: hoursLabel(current),
        onTap: () async {
          final value = await _pick<double>(context, label, [
            for (final h in before ? const [0.5, 1.0, 2.0, 3.0] : const [0.5, 1.0, 2.0])
              (h, hoursLabel(h), Icons.schedule),
          ], current);
          if (value != null) {
            setState(() => before ? _before = value : _after = value);
          }
        },
      );
    }

    Widget intensityRow({required bool day}) {
      final current = day ? _load : _intensity;
      final label = day ? i18n.fuelLoad : i18n.fuelIntensity;
      return _OptionRow(
        key: ValueKey(day ? 'fuel-option-load' : 'fuel-option-intensity'),
        icon: Icons.speed,
        label: label,
        value: intensityLabel(current),
        onTap: () async {
          final value = await _pick<FuelIntensity>(context, label, [
            for (final v in FuelIntensity.values) (v, intensityLabel(v), Icons.speed),
          ], current);
          if (value != null) {
            setState(() => day ? _load = value : _intensity = value);
          }
        },
      );
    }

    final goalRow = _OptionRow(
      key: const ValueKey('fuel-option-goal'),
      icon: Icons.flag_outlined,
      label: i18n.fuelGoal,
      value: goalLabel(_goal),
      onTap: () async {
        final value = await _pick<FuelGoal>(context, i18n.fuelGoal, [
          for (final g in FuelGoal.values) (g, goalLabel(g), Icons.flag_outlined),
        ], _goal);
        if (value != null) setState(() => _goal = value);
      },
    );
    final sportRow = _OptionRow(
      key: const ValueKey('fuel-option-sport'),
      icon: fuelSportIcon(sport),
      label: i18n.fuelSport,
      value: fuelSportLabel(i18n, sport),
      onTap: () async {
        final value = await _pick<FuelSport>(context, i18n.fuelSport, [
          for (final s in FuelSport.values) (s, fuelSportLabel(i18n, s), fuelSportIcon(s)),
        ], sport);
        if (value != null) setState(() => _sport = value);
      },
    );
    final durationRow = _OptionRow(
      key: const ValueKey('fuel-option-duration'),
      icon: Icons.timer_outlined,
      label: i18n.fuelDuration,
      value: '$minutes min',
      onTap: () async {
        final value = await _pick<int>(context, i18n.fuelDuration, [
          for (final m in _durations) (m, '$m min', Icons.timer_outlined),
        ], minutes);
        if (value != null) setState(() => _minutes = value);
      },
    );
    final weightRow = _OptionRow(
      icon: Icons.monitor_weight_outlined,
      label: i18n.fuelBodyWeight,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const ValueKey('fuel-weight-down'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () => setState(() => _weight = (weight - 0.5).clamp(30, 250)),
          ),
          Text(
            '${NumberFormat('0.0', locale).format(weight)} kg',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          IconButton(
            key: const ValueKey('fuel-weight-up'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => setState(() => _weight = (weight + 0.5).clamp(30, 250)),
          ),
        ],
      ),
    );

    // Each part with its own choices: the session parts ask for the session, the day
    // only for goal and the usual load
    List<Widget> optionsOf(FuelPhase part) => switch (part) {
      FuelPhase.before => [
        timingRow(true),
        sportRow,
        durationRow,
        intensityRow(day: false),
        weightRow,
      ],
      FuelPhase.during => [sportRow, durationRow, intensityRow(day: false), weightRow],
      FuelPhase.after => [
        timingRow(false),
        sportRow,
        durationRow,
        intensityRow(day: false),
        weightRow,
      ],
      FuelPhase.day => [goalRow, intensityRow(day: true), weightRow],
    };

    final bottom = 32 + MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(title: Text(i18n.fuelTitle)),
      body: Column(
        children: [
          Center(
            child: AnimatedBuilder(
              animation: _pages!,
              builder: (context, _) => PillTrack(
                segments: [
                  for (final part in FuelPhase.values)
                    PillSegment(phaseLabel(part), key: ValueKey('fuel-${part.name}')),
                ],
                position: _pages!.hasClients
                    ? (_pages!.page ?? phase.index.toDouble())
                    : phase.index.toDouble(),
                minSegmentWidth: 72,
                onTap: (index) => _go(FuelPhase.values[index]),
              ),
            ),
          ),
          // The whole page swipes between the parts, like the tabs of the app
          Expanded(
            child: PageView(
              key: const ValueKey('fuel-pages'),
              controller: _pages,
              onPageChanged: (index) => setState(() => _phase = FuelPhase.values[index]),
              children: [
                for (final part in FuelPhase.values)
                  ListView(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, bottom),
                    children: [
                      SizedBox(height: 200, child: page(part)),
                      const SizedBox(height: 8),
                      for (final (index, option) in optionsOf(part).indexed) ...[
                        if (index > 0)
                          Divider(
                            height: 1,
                            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                          ),
                        option,
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A choice as a sheet of rows: icon, name and a tick at the chosen one
Future<T?> _pick<T>(
  BuildContext context,
  String title,
  List<(T, String, IconData)> choices,
  T selected,
) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheet) {
    final theme = Theme.of(sheet);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final (value, label, icon) in choices)
              ListTile(
                key: ValueKey('fuel-choice-$value'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: Icon(icon),
                title: Text(label),
                selected: value == selected,
                selectedColor: wgerPrimaryButtonColor,
                trailing: value == selected
                    ? const Icon(Icons.check_rounded, color: wgerPrimaryButtonColor)
                    : null,
                onTap: () => Navigator.of(sheet).pop(value),
              ),
          ],
        ),
      ),
    );
  },
);

/// A setting as a row: icon, name, the chosen value and a chevron to change it
class _OptionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _OptionRow({
    required this.icon,
    required this.label,
    this.value,
    this.onTap,
    this.trailing,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 54,
        child: Row(
          children: [
            Icon(icon, size: 20, color: muted),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
            trailing ??
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value ?? '',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: wgerPrimaryButtonColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, color: muted),
                  ],
                ),
          ],
        ),
      ),
    );
  }
}

String fuelSportLabel(AppLocalizations i18n, FuelSport sport) => switch (sport) {
  FuelSport.cycling => i18n.fuelCycling,
  FuelSport.running => i18n.fuelRunning,
  FuelSport.swimming => i18n.fuelSwimming,
  FuelSport.gym => i18n.fuelGym,
  FuelSport.football => i18n.fuelFootball,
  FuelSport.triathlon => i18n.fuelTriathlon,
  FuelSport.other => i18n.fuelOther,
};

IconData fuelSportIcon(FuelSport sport) => switch (sport) {
  FuelSport.cycling => Icons.directions_bike,
  FuelSport.running => Icons.directions_run,
  FuelSport.swimming => Icons.pool,
  FuelSport.gym => Icons.fitness_center,
  FuelSport.football => Icons.sports_soccer,
  FuelSport.triathlon => Icons.emoji_events_outlined,
  FuelSport.other => Icons.sports,
};

/// One amount large in the middle of its column, its ring filled by what was eaten (on the
/// day view) or full
class _Amount extends StatelessWidget {
  final int value;
  final String unit;
  final String label;
  final Color color;
  final int? eaten;

  const _Amount({
    required this.value,
    required this.unit,
    required this.label,
    required this.color,
    this.eaten,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final share = eaten == null
        ? (value > 0 ? 1.0 : 0.0)
        : (value == 0 ? 0.0 : (eaten! / value).clamp(0.0, 1.0));
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          SizedBox.square(
            dimension: (constraints.maxWidth - 10).clamp(40, 84).toDouble(),
            child: Stack(
              fit: StackFit.expand,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: share),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, fill, _) => CircularProgressIndicator(
                    value: fill,
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.15),
                  ),
                ),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RollingNumber(
                          value == 0 ? '–' : '$value',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                        if (value > 0)
                          Text(unit, style: theme.textTheme.labelSmall?.copyWith(color: muted)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (eaten != null && eaten! > 0)
            Text('$eaten / $value', style: theme.textTheme.labelSmall?.copyWith(color: muted)),
        ],
      ),
    );
  }
}
