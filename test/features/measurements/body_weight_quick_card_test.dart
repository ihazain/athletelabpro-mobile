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
import 'package:wger/features/account/models/user_profile.dart';
import 'package:wger/features/account/providers/user_profile_notifier.dart';
import 'package:wger/features/measurements/models/measurement_entry.dart';
import 'package:wger/features/measurements/providers/body_weight_provider.dart';
import 'package:wger/features/measurements/widgets/body_weight_quick_card.dart';
import 'package:wger/l10n/generated/app_localizations.dart';
import 'package:wger/l10n/localizations_delegates.dart';

import '../../../test_data/body_weight.dart';

class _StubUserProfileNotifier extends UserProfileNotifier {
  @override
  Stream<UserProfile?> build() => Stream.value(UserProfile(id: 1, weightUnitStr: 'kg'));
}

/// What the card logged, instead of writing to the database
final added = <MeasurementEntry>[];

/// The share choice in memory; [fail] makes storing it throw like a lost connection
class _FakeSharing extends BodyWeightSharing {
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
  final category = getBodyWeightCategory();

  setUp(() {
    added.clear();
    _FakeSharing.stored = false;
    _FakeSharing.fail = false;
  });

  Widget card({MeasurementEntry? latest}) => ProviderScope(
    overrides: [
      userProfileProvider.overrideWith(_StubUserProfileNotifier.new),
      bodyWeightCategoryOnlyProvider.overrideWith((ref) => Stream.value(category)),
      latestBodyWeightProvider(category.id!).overrideWith((ref) => Stream.value(latest)),
      bodyWeightLoggerProvider.overrideWithValue((entry) async => added.add(entry)),
      bodyWeightSharingProvider.overrideWith(_FakeSharing.new),
    ],
    child: const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [BodyWeightQuickCard(), BodyWeightShareToggle()]),
        ),
      ),
    ),
  );

  String shown(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('body-weight-value'))).data!;

  testWidgets('starts from the last weight, steps by 0.1 and 1 and logs the value', (tester) async {
    final latest = MeasurementEntry(
      id: 'e1',
      categoryId: category.id!,
      date: DateTime(2026, 11, 20, 7),
      value: 80,
      notes: '',
    );
    await tester.pumpWidget(card(latest: latest));
    await tester.pumpAndSettle();
    expect(shown(tester), '80.0 kg');
    expect(find.byKey(const ValueKey('body-weight-last')), findsOneWidget);
    // Flat on the page, the button says what it does
    expect(find.byType(Card), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('body-weight-log')),
        matching: find.text("Log today's weight"),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('body-weight-minus')));
    await tester.tap(find.byKey(const ValueKey('body-weight-minus')));
    await tester.tap(find.byKey(const ValueKey('body-weight-plus-big')));
    await tester.pump();
    expect(shown(tester), '80.8 kg');

    await tester.tap(find.byKey(const ValueKey('body-weight-log')));
    await tester.pumpAndSettle();
    final entry = added.single;
    expect((entry.value, entry.categoryId, entry.extraData?['unit']), (80.8, category.id, 'kg'));
    expect(find.text('Weight saved'), findsOneWidget);
  });

  testWidgets('without an entry it starts from a usual weight', (tester) async {
    await tester.pumpWidget(card());
    await tester.pumpAndSettle();
    expect(shown(tester), '70.0 kg');
    expect(find.byKey(const ValueKey('body-weight-last')), findsNothing);
  });

  testWidgets('sharing is off until switched on and stays off when it cannot be stored', (
    tester,
  ) async {
    await tester.pumpWidget(card());
    await tester.pumpAndSettle();
    final share = find.byKey(const ValueKey('body-weight-share'));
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
