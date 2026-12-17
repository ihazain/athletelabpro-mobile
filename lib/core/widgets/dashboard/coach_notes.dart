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

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/app_settings_notifier.dart';
import 'package:wger/core/exceptions/http_exception.dart';
import 'package:wger/core/network/wger_base.dart';
import 'package:wger/core/shared_preferences.dart';
import 'package:wger/core/widgets/dashboard/agenda.dart';
import 'package:wger/database/powersync/powersync.dart';
import 'package:wger/features/teams/coach_chat_screen.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// The athlete's reactions to a note of the coaches, by the server's name
const coachNoteReactions = {
  'thumbs_up': '👍',
  'done': '✅',
  'heart': '❤️',
  'strong': '💪',
  'question': '❓',
};

/// A note between the athlete and the coaches of a team
class CoachNote {
  final int id;
  final String text;
  final DateTime created;
  final String team;
  final int? teamId;
  final String author;

  /// Written by the athlete to the coaches
  final bool fromAthlete;

  /// The athlete's reaction, a key of [coachNoteReactions], empty without one
  final String reaction;

  /// The athlete's note this answers: 'session', 'journal' or 'meal', empty for none
  final String refKind;
  final DateTime? refDate;

  /// The athlete's words as the coach answered them
  final String refText;

  const CoachNote({
    required this.id,
    required this.text,
    required this.created,
    required this.team,
    required this.author,
    this.teamId,
    this.fromAthlete = false,
    this.reaction = '',
    this.refKind = '',
    this.refDate,
    this.refText = '',
  });

  factory CoachNote.fromJson(Map<String, dynamic> json) => CoachNote(
    id: json['id'] as int,
    text: json['text'] as String,
    created: DateTime.parse(json['created'] as String),
    team: json['team'] as String? ?? '',
    author: json['author'] as String? ?? '',
    teamId: json['team_id'] as int?,
    fromAthlete: json['from_athlete'] as bool? ?? false,
    reaction: json['reaction'] as String? ?? '',
    refKind: json['ref_kind'] as String? ?? '',
    refDate: DateTime.tryParse(json['ref_date'] as String? ?? ''),
    refText: json['ref_text'] as String? ?? '',
  );
}

/// A team whose coaches the athlete writes to
typedef CoachChatTeam = ({int id, String name});

/// The notes between the athlete and the coaches, newest first, and the teams to write to
class CoachChat {
  final List<CoachChatTeam> teams;
  final List<CoachNote> notes;

  const CoachChat({this.teams = const [], this.notes = const []});

  /// The coaches' notes, without the athlete's own
  Iterable<CoachNote> get fromCoaches => notes.where((note) => !note.fromAthlete);

  /// The athlete writes and reacts only to the coaches of a team they are in
  bool get canAnswer => teams.isNotEmpty;
}

/// Riverpod retries a failed provider by itself; offline that is a request every few
/// seconds. The notes load again when Home is opened or a note arrives.
Duration? _noRetry(int count, Object error) => null;

List<CoachNote> _notes(Object? rows) => [
  if (rows is List)
    for (final row in rows) CoachNote.fromJson(row as Map<String, dynamic>),
];

/// Loads the chat with the coaches from the server. A server without the chat yet gives
/// the coaches' notes only, without teams to write to.
typedef CoachChatFetcher = Future<CoachChat> Function();
final coachChatFetcherProvider = Provider<CoachChatFetcher>((ref) {
  return () async {
    final base = ref.read(wgerBaseProvider);
    try {
      final data = await base.fetch(base.makeUrl('coach-chat'));
      if (data is! Map<String, dynamic>) {
        return const CoachChat();
      }
      return CoachChat(
        teams: [
          for (final team in data['teams'] as List? ?? const [])
            (id: team['id'] as int, name: team['name'] as String),
        ],
        notes: _notes(data['messages']),
      );
    } on WgerHttpException catch (e) {
      if (e.statusCode != 404) {
        rethrow;
      }
      return CoachChat(notes: _notes(await base.fetch(base.makeUrl('coach-notes'))));
    }
  };
});

/// Writes a note of the athlete to the coaches of a team
typedef CoachNoteSender = Future<void> Function(int team, String text);
final coachNoteSenderProvider = Provider<CoachNoteSender>((ref) {
  return (team, text) async {
    final base = ref.read(wgerBaseProvider);
    await base.post({'team': team, 'text': text}, base.makeUrl('coach-chat'));
  };
});

/// Sets the athlete's reaction to a note of the coaches, an empty one takes it back
typedef CoachNoteReactor = Future<void> Function(int note, String reaction);
final coachNoteReactorProvider = Provider<CoachNoteReactor>((ref) {
  return (note, reaction) async {
    final base = ref.read(wgerBaseProvider);
    await base.post(
      {'reaction': reaction},
      base.makeUrl('coach-notes', id: note, objectMethod: 'reaction'),
    );
  };
});

/// Changes whenever PowerSync brings a new, changed or deleted note for the athlete, which
/// happens within a second of the coach writing it.
final coachNotesSignalProvider = StreamProvider.autoDispose<String>((ref) async* {
  final db = await ref.watch(powerSyncInstanceProvider.future);
  yield* db
      .watch(
        'SELECT COUNT(*) AS n, MAX(created) AS latest, GROUP_CONCAT(id) AS ids '
        'FROM teams_teamnote',
      )
      .map((rows) {
        if (rows.isEmpty) {
          return '';
        }
        final row = rows.first;
        return '${row['n']}|${row['latest']}|${row['ids']}';
      });
});

/// The chat with the coaches, loaded again when the synced notes change. It comes from
/// the server, so without a connection it fails.
final coachChatProvider = FutureProvider.autoDispose<CoachChat>(retry: _noRetry, (ref) async {
  ref.watch(coachNotesSignalProvider.select((signal) => signal.value));
  return ref.watch(coachChatFetcherProvider)();
});

/// The current time, replaced in tests
final coachNotesClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

Map<int, DateTime> _decodeSeen(String? raw) {
  if (raw == null || raw.isEmpty) {
    return {};
  }
  try {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return {
      for (final entry in data.entries)
        if (int.tryParse(entry.key) != null && DateTime.tryParse('${entry.value}') != null)
          int.parse(entry.key): DateTime.parse('${entry.value}'),
    };
  } on FormatException {
    return {};
  } on TypeError {
    return {};
  }
}

/// When each note of the coaches was first read, stored on the phone only
final coachNotesSeenProvider = FutureProvider.autoDispose<Map<int, DateTime>>((ref) async {
  final prefs = ref.watch(appSettingsPrefsProvider);
  return _decodeSeen(await prefs.getString(PREFS_COACH_NOTES_SEEN));
});

/// Stores [now] as the first reading of the [shown] notes that have none yet. Notes no
/// longer in [current] (the server's list) are forgotten.
Future<void> markCoachNotesSeen(
  WidgetRef ref,
  Iterable<int> shown,
  Iterable<int> current,
  DateTime now,
) async {
  final prefs = ref.read(appSettingsPrefsProvider);
  final seen = _decodeSeen(await prefs.getString(PREFS_COACH_NOTES_SEEN));
  final keep = current.toSet();
  seen.removeWhere((id, _) => !keep.contains(id));
  for (final id in shown) {
    seen.putIfAbsent(id, () => now);
  }
  await prefs.setString(
    PREFS_COACH_NOTES_SEEN,
    jsonEncode({for (final entry in seen.entries) '${entry.key}': entry.value.toIso8601String()}),
  );
  ref.invalidate(coachNotesSeenProvider);
}

/// The coaches' notes not read in the chat yet
List<CoachNote> unreadCoachNotes(CoachChat chat, Map<int, DateTime> seen) => [
  for (final note in chat.fromCoaches)
    if (!seen.containsKey(note.id)) note,
];

/// The way to the coaches on Home, under the status: how many of their notes are new and
/// the newest line, a tap opens the chat. Hidden without a team and without notes.
class DashboardCoachChat extends ConsumerWidget {
  const DashboardCoachChat({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(coachChatProvider).value;
    final seen = ref.watch(coachNotesSeenProvider).value;
    if (chat == null || seen == null || (!chat.canAnswer && chat.notes.isEmpty)) {
      return const SizedBox.shrink();
    }
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final unreadNotes = unreadCoachNotes(chat, seen);
    final unread = unreadNotes.length;
    // The newest new note of the coaches first, else the newest of both sides
    final newest = unreadNotes.firstOrNull ?? chat.notes.firstOrNull;
    final preview = newest == null
        ? i18n.coachChatStart
        : '${newest.fromAthlete ? i18n.coachChatYou : newest.author}: ${newest.text}';

    // Flat on the page under a hairline, like the status and the heatmap
    return Padding(
      key: const ValueKey('dashboard-coach-chat'),
      padding: const EdgeInsets.only(top: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: agendaInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1),
            InkWell(
              key: const ValueKey('coach-chat-open'),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => const CoachChatScreen())),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                i18n.coachChatTitle.toUpperCase(),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                ),
                              ),
                              if (unread > 0) ...[
                                const SizedBox(width: 10),
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  i18n.coachChatUnread(unread),
                                  key: const ValueKey('coach-chat-unread'),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            preview,
                            key: const ValueKey('coach-chat-preview'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: unread > 0 ? scheme.onSurface : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _quoteIcons = {
  'session': Icons.fitness_center,
  'journal': Icons.menu_book_outlined,
  'meal': Icons.restaurant_outlined,
};

/// The athlete's note a coach answers, above the answer: kind as icon, day and words
class NoteQuote extends StatelessWidget {
  final CoachNote note;

  const NoteQuote(this.note, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final day = note.refDate == null ? '' : '${DateFormat.MMMd(locale).format(note.refDate!)} · ';
    return Container(
      key: ValueKey('coach-note-quote-${note.id}'),
      margin: const EdgeInsets.only(top: 2, bottom: 6),
      padding: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: theme.dividerColor, width: 2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 6),
            child: Icon(_quoteIcons[note.refKind] ?? Icons.format_quote, size: 14, color: muted),
          ),
          Expanded(
            child: Text(
              '$day${note.refText}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ),
        ],
      ),
    );
  }
}
