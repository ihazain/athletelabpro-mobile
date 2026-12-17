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
import 'package:wger/features/routines/screens/routine_list_screen.dart';
import 'package:wger/features/routines/widgets/training_health.dart';
import 'package:wger/features/routines/widgets/training_progress.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// The training tab: the progress, the program and the health values, as sections
class TrainingScreen extends StatelessWidget {
  const TrainingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    return SectionsScreen(
      title: i18n.labelBottomNavWorkout,
      // The progress first: it is what the tab opens on
      sections: [
        PillSegment(
          i18n.trainingProgress,
          icon: Icons.trending_up,
          key: const ValueKey('training-show-progress'),
        ),
        PillSegment(
          i18n.trainingProgram,
          icon: Icons.list_alt_outlined,
          key: const ValueKey('training-show-program'),
        ),
        PillSegment(
          i18n.health,
          icon: Icons.favorite_border,
          key: const ValueKey('training-show-health'),
        ),
      ],
      children: const [
        TrainingProgressView(),
        RoutineListScreen(embedded: true),
        TrainingHealthView(),
      ],
    );
  }
}
