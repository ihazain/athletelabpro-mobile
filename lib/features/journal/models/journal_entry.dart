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

import 'package:drift/drift.dart' as drift;
import 'package:wger/database/powersync/database.dart';

/// One day of the journal: a note (one block per line), a check-in in the morning and one
/// in the evening, each value on a scale of 1 to 5 or not given.
class JournalEntry {
  static const scaleMax = 5;
  static const sleepHoursMax = 24.0;

  /// From this hour of the day on the evening check-in is the one to fill in
  static const eveningFromHour = 15;

  final String? id;

  /// Calendar day, as UTC midnight like every synced date column
  final DateTime date;
  final String note;
  final int? mood;
  final int? energy;
  final int? sleep;
  final int? soreness;
  final int? stress;

  /// Hours slept last night, in half hours
  final double? sleepHours;

  /// The check-in of the evening: mood and energy at the end of the day, how hard it was
  final int? eveningMood;
  final int? eveningEnergy;
  final int? strain;

  /// Whether the athlete's coaches may read the entry
  final bool shared;

  const JournalEntry({
    this.id,
    required this.date,
    this.note = '',
    this.mood,
    this.energy,
    this.sleep,
    this.soreness,
    this.stress,
    this.sleepHours,
    this.eveningMood,
    this.eveningEnergy,
    this.strain,
    this.shared = false,
  });

  /// From the local table, where entries synced before sharing existed lack the value
  const JournalEntry.fromDb({
    required String id,
    required DateTime date,
    required String note,
    int? mood,
    int? energy,
    int? sleep,
    int? soreness,
    int? stress,
    double? sleepHours,
    int? eveningMood,
    int? eveningEnergy,
    int? strain,
    bool? shared,
  }) : this(
         id: id,
         date: date,
         note: note,
         mood: mood,
         energy: energy,
         sleep: sleep,
         soreness: soreness,
         stress: stress,
         sleepHours: sleepHours,
         eveningMood: eveningMood,
         eveningEnergy: eveningEnergy,
         strain: strain,
         shared: shared ?? false,
       );

  /// The blocks of the note: its non-empty lines, nested by their indent
  List<JournalBlock> get blocks => [
    for (final line in note.split('\n'))
      if (line.trim().isNotEmpty) JournalBlock(JournalBlock.levelOf(line), line.trim()),
  ];

  /// Whether the check-in of the morning has a value
  bool get hasMorning =>
      mood != null ||
      energy != null ||
      sleep != null ||
      soreness != null ||
      stress != null ||
      sleepHours != null;

  /// Whether the check-in of the evening has a value
  bool get hasEvening => eveningMood != null || eveningEnergy != null || strain != null;

  bool get isEmpty => blocks.isEmpty && !hasMorning && !hasEvening;

  JournalEntryTableCompanion toCompanion() => JournalEntryTableCompanion(
    id: id == null ? const drift.Value.absent() : drift.Value(id!),
    date: drift.Value(DateTime.utc(date.year, date.month, date.day)),
    note: drift.Value(note),
    mood: drift.Value(mood),
    energy: drift.Value(energy),
    sleep: drift.Value(sleep),
    soreness: drift.Value(soreness),
    stress: drift.Value(stress),
    sleepHours: drift.Value(sleepHours),
    eveningMood: drift.Value(eveningMood),
    eveningEnergy: drift.Value(eveningEnergy),
    strain: drift.Value(strain),
    shared: drift.Value(shared),
  );
}

/// One bullet of a note. Nesting is plain text: two spaces (or a tab) per level, so the
/// note stays readable everywhere, also on the server and in an export.
class JournalBlock {
  static const indent = '  ';
  static const maxLevel = 5;

  final int level;
  final String text;

  const JournalBlock(this.level, this.text);

  static int levelOf(String line) {
    var spaces = 0;
    for (final char in line.split('')) {
      if (char == ' ') {
        spaces += 1;
      } else if (char == '\t') {
        spaces += indent.length;
      } else {
        break;
      }
    }
    return (spaces ~/ indent.length).clamp(0, maxLevel);
  }

  /// Indents (or with [outdent] moves back) the line of [text] that holds [offset]. Returns
  /// the new text and where the cursor goes, so it stays on the same character.
  static (String, int) shiftLine(String text, int offset, {bool outdent = false}) {
    final cursor = offset.clamp(0, text.length);
    final start = cursor == 0 ? 0 : text.lastIndexOf('\n', cursor - 1) + 1;
    final line = text.substring(start);
    if (!outdent) {
      if (levelOf(line) >= maxLevel) {
        return (text, cursor);
      }
      return (text.replaceRange(start, start, indent), cursor + indent.length);
    }
    final removable = line.startsWith(indent)
        ? indent.length
        : (line.startsWith('\t') || line.startsWith(' ') ? 1 : 0);
    final moved = cursor - removable < start ? start : cursor - removable;
    return (text.replaceRange(start, start + removable, ''), moved);
  }
}
