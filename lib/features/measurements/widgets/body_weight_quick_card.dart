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
import 'package:wger/core/formatting/formatting.dart';
import 'package:wger/core/sharing_provider.dart';
import 'package:wger/core/widgets/craft_button.dart';
import 'package:wger/core/widgets/share_toggle.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/measurements/models/measurement_category.dart';
import 'package:wger/features/measurements/models/measurement_entry.dart';
import 'package:wger/features/measurements/models/unit_conversion.dart';
import 'package:wger/features/measurements/providers/body_weight_provider.dart';
import 'package:wger/features/measurements/providers/measurement_notifier.dart';
import 'package:wger/features/measurements/providers/measurement_repository.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// The newest body weight entry of the category, null without one
final latestBodyWeightProvider = StreamProvider.family<MeasurementEntry?, String>(
  (ref, categoryId) => ref
      .watch(measurementRepositoryProvider)
      .watchEntries(categoryId, limit: 1)
      .map((entries) => entries.isEmpty ? null : entries.first),
);

/// Saves a new body weight entry (a provider, so tests need no database)
final bodyWeightLoggerProvider = Provider<Future<void> Function(MeasurementEntry)>(
  (ref) => ref.read(measurementProvider.notifier).addEntry,
);

/// Body weight on top of the Body tab: the last value, a quick way to log today's weight
/// (start from the last value, step by 0.1) and the switch to share it with the coaches.
class BodyWeightQuickCard extends ConsumerStatefulWidget {
  const BodyWeightQuickCard({super.key});

  @override
  ConsumerState<BodyWeightQuickCard> createState() => _BodyWeightQuickCardState();
}

class _BodyWeightQuickCardState extends ConsumerState<BodyWeightQuickCard> {
  static const step = 0.1;
  static const bigStep = 1.0;

  /// A usual weight to start from when there is no entry yet, in kg
  static const startKg = 70.0;

  /// The value being set, null until a stepper is touched (then the last value shows)
  double? _value;
  bool _saving = false;

  double _start(MeasurementCategory category, MeasurementEntry? latest, String unit) {
    if (latest == null) {
      return convertWeight(startKg, from: 'kg', to: unit);
    }
    return convertWeight(latest.value, from: latest.unitOrFallbackFor(category.unit), to: unit);
  }

  double _round(double value) => (value * 10).round() / 10;

  Future<void> _log(MeasurementCategory category, double value, String unit) async {
    final i18n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(bodyWeightLoggerProvider)(
        MeasurementEntry(
          categoryId: category.id!,
          date: DateTime.now(),
          value: value,
          notes: '',
          extraData: {'unit': unit},
        ),
      );
      messenger.showSnackBar(SnackBar(content: Text(i18n.bodyWeightLogged)));
      setState(() => _value = null);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final category = ref.watch(bodyWeightCategoryOnlyProvider).value;
    final profile = ref.watch(userProfileProvider).value;
    if (category == null || profile == null) {
      return const SizedBox.shrink();
    }
    final unit = weightDisplayUnit(profile.isMetric);
    final limits = MetricType.bodyWeight.limits(unit);
    final latest = ref.watch(latestBodyWeightProvider(category.id!)).value;
    final value = _value ?? _start(category, latest, unit);
    final locale = Localizations.localeOf(context).toString();
    final number = NumberFormat('0.0', locale);

    // From the value as it is now, so quick taps in one frame all count
    void change(double by) => setState(() {
      final current = _value ?? value;
      _value = _round((current + by).clamp(limits.min, limits.max).toDouble());
    });

    // Flat on the page, without a card: the steps around the value, the button logs it
    return Padding(
      key: const ValueKey('body-weight-card'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (latest != null)
            Center(
              child: Text(
                i18n.bodyWeightLast(
                  '${number.format(_start(category, latest, unit))} ${weightUnit(profile.isMetric, context)}',
                  DateFormat.MMMd(locale).format(latest.date.toLocal()),
                ),
                key: const ValueKey('body-weight-last'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const ValueKey('body-weight-minus-big'),
                icon: const Icon(Icons.keyboard_double_arrow_left),
                onPressed: () => change(-bigStep),
              ),
              IconButton(
                key: const ValueKey('body-weight-minus'),
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => change(-step),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '${number.format(value)} ${weightUnit(profile.isMetric, context)}',
                  key: const ValueKey('body-weight-value'),
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                key: const ValueKey('body-weight-plus'),
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => change(step),
              ),
              IconButton(
                key: const ValueKey('body-weight-plus-big'),
                icon: const Icon(Icons.keyboard_double_arrow_right),
                onPressed: () => change(bigStep),
              ),
            ],
          ),
          Center(
            child: CraftButton(
              key: const ValueKey('body-weight-log'),
              onPressed: _saving ? null : () => _log(category, value, unit),
              icon: const Icon(Icons.check),
              label: Text(i18n.bodyWeightLogToday),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sharing the body weight with the coaches, floating above the nav bar of the Body page
class BodyWeightShareToggle extends ConsumerWidget {
  const BodyWeightShareToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final sharing = ref.watch(bodyWeightSharingProvider);

    Future<void> share(bool shared) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref.read(bodyWeightSharingProvider.notifier).set(shared);
      } catch (_) {
        messenger.showSnackBar(SnackBar(content: Text(i18n.bodyWeightShareFailed)));
      }
    }

    return ShareToggle(
      key: const ValueKey('body-weight-share'),
      label: i18n.bodyWeightShare,
      // A line only when the setting can't be read offline
      error: sharing.hasError ? i18n.bodyWeightShareOffline : null,
      value: sharing.value ?? false,
      onChanged: sharing.hasValue ? share : null,
      floating: true,
    );
  }
}
