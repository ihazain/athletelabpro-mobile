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
import 'package:wger/core/network/wger_base.dart';

/// A share choice of the athlete (see the sharing endpoint). The choices live on the server
/// (not in a synced table), so they need a connection.
abstract class ServerSharing extends AsyncNotifier<bool> {
  static const path = 'sharing';

  /// The field of the sharing endpoint
  String get field;

  @override
  Future<bool> build() async {
    final base = ref.read(wgerBaseProvider);
    final data = await base.fetch(base.makeUrl(path));
    return data is Map && data[field] == true;
  }

  /// Stores the choice; on failure the old value stays and the error is thrown on
  Future<void> set(bool shared) async {
    final base = ref.read(wgerBaseProvider);
    final before = state;
    state = AsyncData(shared);
    try {
      await base.patch({field: shared}, base.makeUrl(path));
    } catch (_) {
      state = before;
      rethrow;
    }
  }
}

/// Whether the athlete shares the body weight with the coaches of their teams
class BodyWeightSharing extends ServerSharing {
  @override
  String get field => 'body_weight';
}

/// Whether the athlete shares the nutrition diary with the nutrition coaches of their teams
class NutritionSharing extends ServerSharing {
  @override
  String get field => 'nutrition';
}

/// Not retried by itself: offline that would be a request every few seconds
Duration? _noRetry(int count, Object error) => null;

final bodyWeightSharingProvider = AsyncNotifierProvider.autoDispose<BodyWeightSharing, bool>(
  BodyWeightSharing.new,
  retry: _noRetry,
);

final nutritionSharingProvider = AsyncNotifierProvider.autoDispose<NutritionSharing, bool>(
  NutritionSharing.new,
  retry: _noRetry,
);
