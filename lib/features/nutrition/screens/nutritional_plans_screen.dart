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
import 'package:wger/core/wide_screen_wrapper.dart';
import 'package:wger/features/nutrition/widgets/drink_sheet.dart';
import 'package:wger/features/nutrition/widgets/fuel_calculator.dart';
import 'package:wger/features/nutrition/widgets/nutrition_share_tile.dart';
import 'package:wger/features/nutrition/widgets/nutrition_today.dart';
import 'package:wger/features/nutrition/widgets/nutritional_plans_list.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

class NutritionalPlansScreen extends ConsumerWidget {
  /// Without an own app bar, as a section of the body and nutrition tab
  final bool embedded;

  const NutritionalPlansScreen({this.embedded = false});

  static const routeName = '/nutrition';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    return Scaffold(
      appBar: embedded ? null : AppBar(title: Text(i18n.labelBottomNavNutrition)),
      body: const WidescreenWrapper(
        child: NutritionalPlansList(
          header: Column(
            children: [NutritionToday(), NutritionShareTile(), FuelCalculatorButton()],
          ),
        ),
      ),
      floatingActionButton: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [LogMealButton(), SizedBox(width: 10), DrinkButton()],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
