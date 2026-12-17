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

import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/core/widgets/sections_screen.dart';
import 'package:wger/features/measurements/screens/measurement_categories_screen.dart';
import 'package:wger/features/nutrition/screens/nutritional_plans_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// One tab for the body (weight, measurements) and nutrition, as two sections
class BodyNutritionScreen extends StatelessWidget {
  const BodyNutritionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    return SectionsScreen(
      title: i18n.bodyAndNutrition,
      sections: [
        PillSegment(
          i18n.labelBottomNavBody,
          icon: Icons.monitor_weight_outlined,
          key: const ValueKey('body-nutrition-show-body'),
        ),
        PillSegment(
          i18n.labelBottomNavNutrition,
          icon: Icons.restaurant_outlined,
          key: const ValueKey('body-nutrition-show-nutrition'),
        ),
      ],
      children: const [
        MeasurementCategoriesScreen(embedded: true),
        NutritionalPlansScreen(embedded: true),
      ],
    );
  }
}
