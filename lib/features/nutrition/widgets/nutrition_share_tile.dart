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
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/share_toggle.dart';
import 'package:wger/core/sharing_provider.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// The switch on the Nutrition tab to share the diary with the nutrition coaches.
class NutritionShareTile extends ConsumerWidget {
  const NutritionShareTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final sharing = ref.watch(nutritionSharingProvider);

    Future<void> share(bool shared) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref.read(nutritionSharingProvider.notifier).set(shared);
      } catch (_) {
        messenger.showSnackBar(SnackBar(content: Text(i18n.bodyWeightShareFailed)));
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ShareToggle(
        key: const ValueKey('nutrition-share'),
        label: i18n.nutritionShare,
        // A line only when the setting can't be read offline
        error: sharing.hasError ? i18n.bodyWeightShareOffline : null,
        value: sharing.value ?? false,
        onChanged: sharing.hasValue ? share : null,
      ),
    );
  }
}
