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

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wger/database/powersync/database.dart';
import 'package:wger/features/journal/models/journal_entry.dart';

final journalRepositoryProvider = Provider<JournalRepository>(
  (ref) => JournalRepository(ref.read(driftPowerSyncDatabase)),
);

/// All journal entries of the user, newest day first
final journalEntriesProvider = StreamProvider<List<JournalEntry>>(
  (ref) => ref.watch(journalRepositoryProvider).watchAll(),
);

/// Reads and writes the journal in the local PowerSync table; the sync brings the
/// changes to the server, also when they were made offline.
class JournalRepository {
  final DriftPowersyncDatabase _db;

  JournalRepository(this._db);

  Stream<List<JournalEntry>> watchAll() {
    return (_db.select(_db.journalEntryTable)..orderBy([
          (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
          (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
        ]))
        .watch();
  }

  /// Saves the entry: a new one (without id) is added, an existing one replaced. An entry
  /// left empty is removed, so the journal holds no blank days.
  Future<void> save(JournalEntry entry) async {
    final id = entry.id;
    if (entry.isEmpty) {
      if (id != null) {
        await delete(id);
      }
      return;
    }
    if (id == null) {
      await _db.into(_db.journalEntryTable).insert(entry.toCompanion());
      return;
    }
    await (_db.update(_db.journalEntryTable)..where((t) => t.id.equals(id))).write(
      entry.toCompanion(),
    );
  }

  Future<void> delete(String id) async {
    await (_db.delete(_db.journalEntryTable)..where((t) => t.id.equals(id))).go();
  }
}
