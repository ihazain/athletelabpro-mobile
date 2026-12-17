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
import 'package:wger/features/journal/models/journal_entry.dart';

void main() {
  test('blocks nest by two spaces or a tab, empty lines are skipped', () {
    final entry = JournalEntry(
      date: DateTime.utc(2026, 11, 19),
      note: 'Top\n  Child\n\n\tTab child\n      Grandchild',
    );
    expect(entry.blocks.map((b) => (b.level, b.text)), [
      (0, 'Top'),
      (1, 'Child'),
      (1, 'Tab child'),
      (3, 'Grandchild'),
    ]);
  });

  test('indent adds two spaces to the line of the cursor and keeps the cursor on its letter', () {
    final (text, cursor) = JournalBlock.shiftLine('One\nTwo', 6);
    expect(text, 'One\n  Two');
    expect(cursor, 8);
  });

  test('outdent removes one level, never more than the line has', () {
    expect(JournalBlock.shiftLine('One\n    Two', 9, outdent: true), ('One\n  Two', 7));
    expect(JournalBlock.shiftLine('One\nTwo', 5, outdent: true), ('One\nTwo', 5));
    expect(JournalBlock.shiftLine('\tTab', 2, outdent: true), ('Tab', 1));
  });

  test('indent stops at the deepest level', () {
    final deepest = JournalBlock.indent * JournalBlock.maxLevel;
    expect(JournalBlock.shiftLine('${deepest}X', 0).$1, '${deepest}X');
  });
}
