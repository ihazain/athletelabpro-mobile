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
import 'package:wger/features/routines/widgets/forms/ruler.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

void main() {
  late num? value;
  late int? unit;

  Future<void> pump(
    WidgetTester tester, {
    num? start = 80,
    num step = 2.5,
    Axis axis = Axis.horizontal,
  }) async {
    value = start;
    unit = 1;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 360,
              child: RulerInput(
                axis: axis,
                label: 'Weight',
                value: value,
                step: step,
                max: 500,
                onChanged: (v) => setState(() => value = v),
                units: const [(1, 'kg'), (2, 'lb')],
                unitId: unit,
                onUnitChanged: (id) => setState(() => unit = id),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('dragging the scale moves the value by whole steps', (tester) async {
    await pump(tester);
    expect(find.text('80'), findsOneWidget);

    // Four ticks to the left: four steps up
    await tester.drag(
      find.byKey(const ValueKey('ruler-scale')),
      const Offset(-4 * RulerInput.spacing, 0),
    );
    await tester.pumpAndSettle();
    expect(value, 90);
    expect(find.text('90'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('ruler-scale')),
      const Offset(2 * RulerInput.spacing, 0),
    );
    await tester.pumpAndSettle();
    expect(value, 85);
  });

  testWidgets('a tap on the number lets it be typed', (tester) async {
    await pump(tester);

    await tester.tap(find.byKey(const ValueKey('ruler-value')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('ruler-typed')), '82.5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(value, 82.5);
    expect(find.text('82.5'), findsOneWidget);
  });

  testWidgets('the unit is chosen from its menu', (tester) async {
    await pump(tester);

    await tester.tap(find.byKey(const ValueKey('ruler-unit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('lb').last);
    await tester.pumpAndSettle();

    expect(unit, 2);
  });

  testWidgets('the vertical ruler: dragging up raises the value, the number at the pointer', (
    tester,
  ) async {
    await pump(tester, axis: Axis.vertical);
    expect(find.text('80'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('ruler-scale')),
      const Offset(0, -3 * RulerInput.spacing),
    );
    await tester.pumpAndSettle();
    expect(value, 87.5);

    // The number stays tappable to type a value
    await tester.tap(find.byKey(const ValueKey('ruler-value')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ruler-typed')), findsOneWidget);
  });

  testWidgets('a fast swipe moves only as far as the finger, no flying on', (tester) async {
    await pump(tester, start: 0, step: 1, axis: Axis.vertical);

    await tester.fling(
      find.byKey(const ValueKey('ruler-scale')),
      const Offset(0, -5 * RulerInput.spacing),
      4000,
    );
    await tester.pumpAndSettle();
    expect(value, 5);
  });
}
