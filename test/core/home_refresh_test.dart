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
import 'package:wger/core/home_refresh.dart';
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/widgets/dashboard/coach_notes.dart';
import 'package:wger/features/calendar/calendar_events.dart';

class _Online extends NetworkStatus {
  int checks = 0;

  @override
  bool build() => true;

  @override
  Future<bool> check({Duration timeout = Duration.zero, bool optimistic = false}) async {
    checks++;
    return true;
  }
}

void main() {
  test('the refresh checks the connection and loads the calendar and the coaches again', () async {
    var calendar = 0;
    var chat = 0;
    final network = _Online();
    final container = ProviderContainer.test(
      overrides: [
        networkStatusProvider.overrideWith(() => network),
        networkAdapterAvailableProvider.overrideWithValue(true),
        calendarSignalProvider.overrideWith((ref) => Stream.value('')),
        calendarFetcherProvider.overrideWithValue((start, end) async {
          calendar++;
          return const [];
        }),
        coachNotesSignalProvider.overrideWith((ref) => Stream.value('')),
        coachChatFetcherProvider.overrideWithValue(() async {
          chat++;
          return const CoachChat();
        }),
      ],
    );
    final subscriptions = [
      container.listen(upcomingCalendarProvider, (_, _) {}),
      container.listen(coachChatProvider, (_, _) {}),
    ];
    await container.read(upcomingCalendarProvider.future);
    await container.read(coachChatProvider.future);
    await Future<void>.delayed(Duration.zero);
    final before = (calendar, chat);

    await container.read(homeRefreshProvider)();
    await container.read(coachChatProvider.future);

    expect(network.checks, greaterThan(0));
    expect(calendar, before.$1 + 1);
    expect(chat, before.$2 + 1);
    for (final subscription in subscriptions) {
      subscription.close();
    }
  });
}
