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

import 'package:material_ui/material_ui.dart';
import 'package:wger/core/wide_screen_wrapper.dart';
import 'package:wger/features/measurements/widgets/body_weight_quick_card.dart';
import 'package:wger/features/measurements/widgets/categories.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

class MeasurementCategoriesScreen extends StatelessWidget {
  /// Without an own app bar, as a section of the body and nutrition tab
  final bool embedded;

  const MeasurementCategoriesScreen({this.embedded = false});

  static const routeName = '/measurement-categories';

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    return Scaffold(
      appBar: embedded ? null : AppBar(title: Text(i18n.labelBottomNavBody)),
      body: const WidescreenWrapper(
        child: Column(
          children: [
            BodyWeightQuickCard(),
            Expanded(child: CategoriesList()),
          ],
        ),
      ),
      // At the height of the meal button of the Nutrition tab
      floatingActionButton: const BodyWeightShareToggle(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
