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
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/dashboard/coach_notes.dart';
import 'package:wger/core/widgets/pill_segments.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// The notes with the coaches as a chat: theirs on the left with the athlete's reaction,
/// the athlete's own on the right, newest at the bottom, and a line to write to them.
/// Opening it marks the coaches' notes as read.
class CoachChatScreen extends ConsumerStatefulWidget {
  const CoachChatScreen({super.key});

  @override
  ConsumerState<CoachChatScreen> createState() => _CoachChatScreenState();
}

class _CoachChatScreenState extends ConsumerState<CoachChatScreen> {
  final _text = TextEditingController();
  int? _team;
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _failed() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).coachChatFailed)));
  }

  Future<void> _send(int team) async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(coachNoteSenderProvider)(team, text);
      _text.clear();
      ref.invalidate(coachChatProvider);
    } catch (_) {
      if (mounted) {
        _failed();
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _react(CoachNote note) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => _ReactionSheet(current: note.reaction),
    );
    if (chosen == null) {
      return;
    }
    try {
      await ref.read(coachNoteReactorProvider)(note.id, chosen);
      ref.invalidate(coachChatProvider);
    } catch (_) {
      if (mounted) {
        _failed();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final chat = ref.watch(coachChatProvider);
    final value = chat.value;
    final seen = ref.watch(coachNotesSeenProvider).value;
    if (value != null && seen != null) {
      final unread = unreadCoachNotes(value, seen);
      if (unread.isNotEmpty) {
        final now = ref.read(coachNotesClockProvider)();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          markCoachNotesSeen(
            ref,
            unread.map((note) => note.id),
            value.fromCoaches.map((note) => note.id),
            now,
          );
        });
      }
    }

    // Writes to the chosen team, else to the team of the newest note, else the first
    final teams = value?.teams ?? const <CoachChatTeam>[];
    final newestTeam = value?.notes.firstOrNull?.teamId;
    final team = teams.any((t) => t.id == _team)
        ? _team
        : teams.any((t) => t.id == newestTeam)
        ? newestTeam
        : teams.firstOrNull?.id;

    return Scaffold(
      appBar: AppBar(title: Text(i18n.coachChatTitle)),
      body: Column(
        children: [
          Expanded(
            child: switch (chat) {
              AsyncData(:final value) when value.notes.isNotEmpty => ListView.builder(
                key: const ValueKey('coach-chat-list'),
                reverse: true,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                itemCount: value.notes.length,
                itemBuilder: (context, index) {
                  final note = value.notes[index];
                  return note.fromAthlete
                      ? _OwnNote(note)
                      : _CoachNote(note, onReact: value.canAnswer ? () => _react(note) : null);
                },
              ),
              AsyncData(:final value) => _Hint(
                value.canAnswer ? i18n.coachChatStart : i18n.coachNotesEmpty,
              ),
              AsyncError() => _Hint(i18n.coachChatOffline),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
          if (team != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (teams.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Center(
                          child: PillSegments<int>(
                            key: const ValueKey('coach-chat-teams'),
                            values: [for (final t in teams) t.id],
                            selected: team,
                            onChanged: (id) => setState(() => _team = id),
                            segment: (id) => PillSegment(
                              teams.firstWhere((t) => t.id == id).name,
                              key: ValueKey('coach-chat-team-$id'),
                            ),
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('coach-chat-text'),
                            controller: _text,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: coachNoteMaxLength,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              hintText: i18n.coachChatHint,
                              counterText: '',
                              isDense: true,
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(22),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // In the colour of the own notes, the arrow centred in the circle
                        IconButton.filled(
                          key: const ValueKey('coach-chat-send'),
                          tooltip: i18n.coachChatSend,
                          style: IconButton.styleFrom(
                            backgroundColor: scheme.secondaryContainer,
                            foregroundColor: scheme.onSecondaryContainer,
                            disabledBackgroundColor: scheme.secondaryContainer.withValues(
                              alpha: 0.5,
                            ),
                            fixedSize: const Size.square(44),
                            padding: EdgeInsets.zero,
                          ),
                          icon: const Icon(Icons.arrow_upward_rounded, size: 24),
                          onPressed: _sending ? null : () => _send(team),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The longest note the server takes
const coachNoteMaxLength = 2000;

class _Hint extends StatelessWidget {
  final String text;

  const _Hint(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          key: const ValueKey('coach-chat-hint'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

String _when(CoachNote note, String locale) =>
    DateFormat.MMMd(locale).add_Hm().format(note.created.toLocal());

/// A note of a coach: who and when above the text, the reaction under it
class _CoachNote extends StatelessWidget {
  final CoachNote note;
  final VoidCallback? onReact;

  _CoachNote(this.note, {this.onReact}) : super(key: ValueKey('coach-note-${note.id}'));

  @override
  Widget build(BuildContext context) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final reaction = coachNoteReactions[note.reaction];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [note.author, note.team, _when(note, locale)].where((s) => s.isNotEmpty).join(' · '),
            style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          if (note.refText.isNotEmpty) NoteQuote(note),
          Text(note.text, style: theme.textTheme.bodyLarge),
          if (onReact != null && reaction == null)
            IconButton(
              key: ValueKey('coach-note-react-${note.id}'),
              tooltip: i18n.coachChatReact,
              visualDensity: VisualDensity.compact,
              iconSize: 20,
              color: scheme.onSurfaceVariant,
              icon: const Icon(Icons.add_reaction_outlined),
              onPressed: onReact,
            )
          else if (onReact != null)
            TextButton(
              key: ValueKey('coach-note-react-${note.id}'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(40, 36),
              ),
              onPressed: onReact,
              child: Text(reaction!, style: const TextStyle(fontSize: 20)),
            )
          else if (reaction != null)
            Text(reaction, style: const TextStyle(fontSize: 20)),
        ],
      ),
    );
  }
}

/// A note of the athlete, on the right
class _OwnNote extends StatelessWidget {
  final CoachNote note;

  _OwnNote(this.note) : super(key: ValueKey('coach-note-${note.id}'));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, left: 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.secondaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Text(
                note.text,
                style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSecondaryContainer),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            [note.team, _when(note, locale)].where((s) => s.isNotEmpty).join(' · '),
            style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// The reactions to choose from; the current one again takes it back
class _ReactionSheet extends StatelessWidget {
  final String current;

  const _ReactionSheet({required this.current});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final MapEntry(:key, :value) in coachNoteReactions.entries)
              InkResponse(
                key: ValueKey('coach-reaction-$key'),
                radius: 30,
                onTap: () => Navigator.of(context).pop(key == current ? '' : key),
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: key == current ? scheme.secondaryContainer : null,
                  ),
                  child: Text(value, style: const TextStyle(fontSize: 28)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
