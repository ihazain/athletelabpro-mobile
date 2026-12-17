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

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/core/widgets/sections_screen.dart';

void main() {
  Widget render() => MaterialApp(
    home: SectionsScreen(
      title: 'Training',
      actions: const [Icon(Icons.more_vert, key: ValueKey('menu'))],
      sections: const [
        PillSegment('Program', key: ValueKey('show-program')),
        PillSegment('Progress', key: ValueKey('show-progress')),
      ],
      children: [
        ListView(key: const ValueKey('program'), children: const [Text('Program page')]),
        ListView(key: const ValueKey('progress'), children: const [Text('Progress page')]),
      ],
    ),
  );

  testWidgets('the switch and a swipe change the section, the menu stays', (tester) async {
    await tester.pumpWidget(render());

    expect(find.text('Program page'), findsOneWidget);
    expect(find.byKey(const ValueKey('menu')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('show-progress')));
    await tester.pumpAndSettle();
    expect(find.text('Progress page'), findsOneWidget);
    expect(find.text('Program page'), findsNothing);
    expect(find.byKey(const ValueKey('menu')), findsOneWidget);

    await tester.fling(find.byKey(const ValueKey('progress')), const Offset(400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Program page'), findsOneWidget);
  });

  testWidgets('a section keeps its scroll position while the other one is shown', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SectionsScreen(
          title: 'Tab',
          sections: const [
            PillSegment('A', key: ValueKey('show-a')),
            PillSegment('B', key: ValueKey('show-b')),
          ],
          children: [
            ListView(
              key: const ValueKey('a'),
              children: [for (var i = 0; i < 50; i++) SizedBox(height: 60, child: Text('Row $i'))],
            ),
            const Text('B page'),
          ],
        ),
      ),
    );

    await tester.drag(find.byKey(const ValueKey('a')), const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(find.text('Row 0'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('show-b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('show-a')));
    await tester.pumpAndSettle();
    expect(find.text('Row 0'), findsNothing);
  });
}
