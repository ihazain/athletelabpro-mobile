/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2020 - 2026 wger Team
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
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/glass_nav_bar.dart';
import 'package:wger/core/widgets/pill_segments.dart';

void main() {
  const items = [
    GlassNavItem(FontAwesomeIcons.dumbbell, 'Workout'),
    GlassNavItem(FontAwesomeIcons.utensils, 'Nutrition'),
    GlassNavItem(FontAwesomeIcons.house, 'Today in Focus', prominent: true),
    GlassNavItem(FontAwesomeIcons.weightScale, 'Body'),
    GlassNavItem(FontAwesomeIcons.bookOpen, 'Journal'),
  ];

  Future<List<int>> pumpBar(WidgetTester tester, {int selected = 2}) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: GlassNavBar(
            items: items,
            selectedIndex: selected,
            onSelected: taps.add,
          ),
        ),
      ),
    );
    return taps;
  }

  testWidgets('the blue thumb sits behind the current item and slides to a new one', (
    tester,
  ) async {
    await pumpBar(tester);

    final thumb = find.byKey(const ValueKey('glass-nav-thumb'));
    double centre(String key) => tester.getCenter(find.byKey(ValueKey(key))).dx;
    expect(tester.getCenter(thumb).dx, closeTo(centre('glass-nav-2'), 1));
    final home = find.byKey(const ValueKey('glass-nav-2'));
    final icon = tester.widget<FaIcon>(find.descendant(of: home, matching: find.byType(FaIcon)));
    final scheme = Theme.of(tester.element(home)).colorScheme;
    expect(icon.color, pillSelectedColor(scheme));

    await pumpBar(tester, selected: 4);
    await tester.pump(const Duration(milliseconds: 100));
    // Moving, not jumping
    expect(tester.getCenter(thumb).dx, greaterThan(centre('glass-nav-2')));
    expect(tester.getCenter(thumb).dx, lessThan(centre('glass-nav-4')));
    await tester.pumpAndSettle();
    expect(tester.getCenter(thumb).dx, closeTo(centre('glass-nav-4'), 1));

    // The same gap above, below and beside the thumb, as the segmented controls on the web
    final bar = tester.getRect(find.byKey(const ValueKey('glass-nav-bar')));
    final pane = tester.getRect(thumb);
    expect(pane.top - bar.top, closeTo(GlassNavBar.inset, 0.5));
    expect(bar.bottom - pane.bottom, closeTo(GlassNavBar.inset, 0.5));
    expect(bar.right - pane.right, closeTo(GlassNavBar.inset, 0.5));

    // No ripple or highlight line, the slider alone shows the selection
    expect(
      find.descendant(of: find.byType(GlassNavBar), matching: find.byType(InkResponse)),
      findsNothing,
    );
  });

  testWidgets('home is drawn larger, the bar keeps its height', (tester) async {
    await pumpBar(tester, selected: 0);

    double size(int index) => tester
        .widget<FaIcon>(
          find.descendant(
            of: find.byKey(ValueKey('glass-nav-$index')),
            matching: find.byType(FaIcon),
          ),
        )
        .size!;
    expect(size(2), greaterThan(size(1)));
    expect(tester.getSize(find.byKey(const ValueKey('glass-nav-bar'))).height, GlassNavBar.height);
  });

  testWidgets('the bar floats in the middle, only as wide as its items', (tester) async {
    await pumpBar(tester);

    final bar = tester.getRect(find.byKey(const ValueKey('glass-nav-bar')));
    expect(bar.width, items.length * GlassNavBar.itemWidth + 2 * GlassNavBar.inset);
    expect(bar.center.dx, closeTo(200, 1));
    final first = tester.getCenter(find.byKey(const ValueKey('glass-nav-0'))).dx;
    final second = tester.getCenter(find.byKey(const ValueKey('glass-nav-1'))).dx;
    expect(second - first, closeTo(GlassNavBar.itemWidth, 0.5));
  });

  testWidgets('tapping an item reports its index', (tester) async {
    final taps = await pumpBar(tester, selected: 0);

    await tester.tap(find.byKey(const ValueKey('glass-nav-2')));
    await tester.tap(find.byKey(const ValueKey('glass-nav-4')));
    await tester.tap(find.byKey(const ValueKey('glass-nav-0')));

    expect(taps, [2, 4, 0]);
  });

  testWidgets('every item has its label for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpBar(tester);

    for (final item in items) {
      expect(find.bySemanticsLabel(item.label), findsOneWidget);
    }
    handle.dispose();
  });

  testWidgets('the round button sits beside the bar; with nothing in the bar chosen, no thumb', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: GlassNavBar(
            items: items.sublist(0, 3),
            selectedIndex: -1,
            onSelected: (_) {},
            trailing: GlassNavButton(
              key: const ValueKey('more'),
              icon: Icons.add,
              tooltip: 'More',
              selected: true,
              badge: true,
              onTap: () => opened++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bar = tester.getRect(find.byKey(const ValueKey('glass-nav-bar')));
    final more = tester.getRect(find.byKey(const ValueKey('more')));
    expect(more.left, greaterThan(bar.right));
    expect(more.center.dy, closeTo(bar.center.dy, 1));
    final thumb = tester.widget<AnimatedOpacity>(
      find
          .ancestor(
            of: find.byType(DecoratedBox),
            matching: find.byType(AnimatedOpacity),
          )
          .first,
    );
    expect(thumb.opacity, 0);
    expect(find.byKey(const ValueKey('glass-nav-more-badge')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('more')));
    expect(opened, 1);
  });
}
