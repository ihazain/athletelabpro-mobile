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
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/share_toggle.dart';
import 'package:wger/core/sharing_provider.dart';
import 'package:wger/features/nutrition/widgets/nutrition_share_tile.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

/// The share choice in memory; [fail] makes storing it throw like a lost connection
class _FakeSharing extends NutritionSharing {
  static var stored = false;
  static var fail = false;

  @override
  Future<bool> build() async => stored;

  @override
  Future<void> set(bool shared) async {
    if (fail) {
      throw Exception('offline');
    }
    stored = shared;
    state = AsyncData(shared);
  }
}

void main() {
  setUp(() {
    _FakeSharing.stored = false;
    _FakeSharing.fail = false;
  });

  Widget tile() => ProviderScope(
    overrides: [nutritionSharingProvider.overrideWith(_FakeSharing.new)],
    child: const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: NutritionShareTile()),
    ),
  );

  test('the nutrition choice uses its own field of the sharing endpoint', () {
    expect(NutritionSharing().field, 'nutrition');
    expect(BodyWeightSharing().field, 'body_weight');
  });

  testWidgets('sharing the diary is off until switched on and stays when it cannot be stored', (
    tester,
  ) async {
    await tester.pumpWidget(tile());
    await tester.pumpAndSettle();
    final share = find.byKey(const ValueKey('nutrition-share'));
    expect(tester.widget<ShareToggle>(share).value, isFalse);

    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(_FakeSharing.stored, isTrue);
    expect(tester.widget<ShareToggle>(share).value, isTrue);

    _FakeSharing.fail = true;
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(_FakeSharing.stored, isTrue);
    expect(find.text('Your choice could not be saved. Check your connection.'), findsOneWidget);
  });
}
