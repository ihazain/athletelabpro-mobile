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

/// The sections of a tab, as a pill switch under the app bar's title. The thumb follows
/// [controller] while the pages are swiped.
class ViewSwitch extends StatelessWidget implements PreferredSizeWidget {
  final TabController controller;
  final List<PillSegment> sections;

  const ViewSwitch({super.key, required this.controller, required this.sections});

  static const double height = 42;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Center(
        child: AnimatedBuilder(
          animation: controller.animation!,
          // Three or more sections go without icons and narrower, so the pill stays compact
          builder: (context, _) => PillTrack(
            segments: sections.length < 3
                ? sections
                : [
                    for (final s in sections) PillSegment(s.label, tooltip: s.tooltip, key: s.key),
                  ],
            minSegmentWidth: sections.length < 3 ? 116 : 84,
            position: controller.animation!.value,
            onTap: controller.animateTo,
          ),
        ),
      ),
    );
  }
}
