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

/// The platform role of the user, as the server's /api/v2/role/ tells it: platform_admin,
/// org_admin, coach, solo_coach or athlete
typedef RoleFetcher = Future<String> Function();

final roleFetcherProvider = Provider<RoleFetcher>((ref) {
  final base = ref.watch(wgerBaseProvider);
  return () async {
    final data = await base.fetch(base.makeUrl('role'));
    return data is Map ? data['role'] as String? ?? 'athlete' : 'athlete';
  };
});

/// The role of the user who is logged in; loaded again after a new login. Without an
/// answer (offline, an error) the user counts as an athlete, the role with the fewest tools.
final platformRoleProvider = FutureProvider<String>((ref) async {
  try {
    return await ref.watch(roleFetcherProvider)();
  } catch (_) {
    return 'athlete';
  }
});

/// Whether the user shapes the app beyond what the coaches set up: creates programs on
/// Home, shows and hides the parts of Today in Focus. Athletes get what their coaches
/// define; also while the role is loading.
final mayShapeAppProvider = Provider<bool>((ref) {
  final role = ref.watch(platformRoleProvider).value;
  return role != null && role != 'athlete';
});
