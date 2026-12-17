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

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wger/core/network/auth_http_client.dart';
import 'package:wger/core/network/network_provider.dart';
import 'package:wger/core/network/wger_base.dart';
import 'package:wger/core/widgets/dashboard/coach_notes.dart';
import 'package:wger/database/powersync/powersync.dart'
    show builtPowerSyncInstance, connectPowerSync, syncStatus, syncWatchdogProvider;
import 'package:wger/features/calendar/calendar_events.dart';
import 'package:wger/features/teams/coach_today.dart';

/// Pulling Home down: connects the sync again when it is not up and loads what Home gets
/// from the server (calendar, coach notes, the coach view) again. Done when the calendar
/// is back; a failure shows in the parts themselves.
final homeRefreshProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    unawaited(ref.read(networkStatusProvider.notifier).check(optimistic: true));

    final db = builtPowerSyncInstance;
    final url = ref.read(wgerBaseProvider).serverUrl;
    // A connect aborts a stream that is up, so only a stream that is not gets one
    if (db != null &&
        url != null &&
        ref.read(networkAdapterAvailableProvider) &&
        !ref.read(syncStatus).connected) {
      final watchdog = ref.read(syncWatchdogProvider);
      watchdog.reset();
      connectPowerSync(
        db,
        url,
        ref.read(authenticatedHttpClientProvider),
        watchdog,
        reason: 'pull to refresh',
      );
    }

    ref.invalidate(calendarRangeProvider);
    ref.invalidate(upcomingCalendarProvider);
    ref.invalidate(coachChatProvider);
    ref.invalidate(coachTodayProvider);
    await ref.read(upcomingCalendarProvider.future).then<void>((_) {}, onError: (_) {});
  };
});
