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
import 'package:wger/core/app_settings_notifier.dart';

/// Whether the journal shows the ratings of each day as bars, remembered on the device
final journalShowRatingsProvider = NotifierProvider<JournalShowRatings, bool>(
  JournalShowRatings.new,
);

class JournalShowRatings extends Notifier<bool> {
  static const prefKey = 'journal.showRatings';

  @override
  bool build() {
    _load();
    return true;
  }

  Future<void> _load() async {
    final stored = await ref.read(appSettingsPrefsProvider).getBool(prefKey);
    if (stored != null && ref.mounted) {
      state = stored;
    }
  }

  Future<void> toggle() async {
    state = !state;
    await ref.read(appSettingsPrefsProvider).setBool(prefKey, state);
  }
}
