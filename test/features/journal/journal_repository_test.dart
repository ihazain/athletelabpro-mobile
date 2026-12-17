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
import 'package:wger/database/powersync/database.dart';
import 'package:wger/features/journal/models/journal_entry.dart';
import 'package:wger/features/journal/providers/journal_repository.dart';

import '../../helpers/in_memory_drift.dart';

void main() {
  late DriftPowersyncDatabase db;
  late JournalRepository repository;

  setUp(() async {
    db = await openTestDatabase();
    repository = JournalRepository(db);
  });
  tearDown(() => db.close());

  test('entries come newest day first, a new one gets an id', () async {
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 18), note: 'Older'));
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 19), note: 'Newer', mood: 4));

    final entries = await repository.watchAll().first;
    expect(entries.map((e) => e.note), ['Newer', 'Older']);
    expect(entries.first.id, isNotNull);
    expect(entries.first.mood, 4);
    expect(entries.first.date, DateTime.utc(2026, 11, 19));
  });

  test('saving an existing entry changes it, saving it empty removes it', () async {
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 19), note: 'Draft'));
    final saved = (await repository.watchAll().first).single;

    await repository.save(
      JournalEntry(id: saved.id, date: saved.date, note: 'Ran 5k\nLegs heavy', sleep: 2),
    );
    final changed = (await repository.watchAll().first).single;
    expect(changed.blocks.map((b) => b.text), ['Ran 5k', 'Legs heavy']);
    expect(changed.sleep, 2);

    await repository.save(JournalEntry(id: saved.id, date: saved.date));
    expect(await repository.watchAll().first, isEmpty);
  });

  test('an empty new entry is not stored', () async {
    await repository.save(JournalEntry(date: DateTime.utc(2026, 11, 19), note: '  \n '));
    expect(await repository.watchAll().first, isEmpty);
  });

  test('the share flag is stored, a row synced without it reads as private', () async {
    await repository.save(
      JournalEntry(date: DateTime.utc(2026, 11, 19), note: 'For the coach', shared: true),
    );
    expect((await repository.watchAll().first).single.shared, isTrue);

    await db.customInsert(
      "INSERT INTO journal_entry (id, date, note, shared) VALUES ('old', '2026-11-01', 'Old', NULL)",
      updates: {db.journalEntryTable},
    );
    final old = (await repository.watchAll().first).last;
    expect((old.id, old.shared), ('old', false));
  });
}
