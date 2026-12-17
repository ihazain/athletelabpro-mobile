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
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:wger/core/home_refresh.dart';
import 'package:wger/core/widgets/dashboard/coach_notes.dart';

import '../screenshots/screenshots_01_dashboard.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  });

  late int refreshed;

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2424);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    refreshed = 0;
    await tester.pumpWidget(
      createDashboardScreen(
        overrides: [
          homeRefreshProvider.overrideWithValue(() async => refreshed++),
          coachNotesSignalProvider.overrideWith((ref) => Stream.value('')),
          coachChatFetcherProvider.overrideWithValue(
            () async => const CoachChat(teams: [(id: 4, name: 'Lions')]),
          ),
        ],
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the status stays under the day, the heatmap below it, no coach chat entry', (
    tester,
  ) async {
    await pumpHome(tester);

    double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
    expect(top('dashboard-status'), greaterThan(top('dashboard-day')));
    expect(top('dashboard-heatmap'), greaterThan(top('dashboard-status')));
    expect(find.byKey(const ValueKey('dashboard-coach-chat')), findsNothing);

    final status = top('dashboard-status');
    await tester.drag(find.byKey(const ValueKey('dashboard-list')), const Offset(0, -300));
    await tester.pump(const Duration(seconds: 1));
    expect(top('dashboard-status'), status);
  });

  testWidgets('pulling Home down loads it again', (tester) async {
    await pumpHome(tester);

    await tester.fling(find.byKey(const ValueKey('dashboard-list')), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(refreshed, 1);
  });
}
