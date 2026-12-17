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

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/visualization_tokens.dart';
import 'package:wger/core/widgets/rolling_number.dart';
import 'package:wger/features/nutrition/providers/hydration.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// "250 ml" or "1 l"
String drinkLabel(int ml) => ml >= 1000 && ml % 1000 == 0 ? '${ml ~/ 1000} l' : '$ml ml';

/// Today's water as a glass: the level rises with every drink, − takes the last one back,
/// + adds a glass, the quick amounts below log a drink in one tap
Future<void> showDrinkSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => const _DrinkSheet(),
);

class _DrinkSheet extends ConsumerWidget {
  const _DrinkSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final drinks = ref.watch(drinksOnProvider(today)).value ?? const [];
    final drunk = drinks.fold<double>(0, (sum, e) => sum + e.value).round();
    final goal = ref.watch(todayTargetsProvider).fluid;
    final color = VizColors.categorical[0];
    final locale = Localizations.localeOf(context).toLanguageTag();

    Future<void> add(int ml) async {
      HapticFeedback.lightImpact();
      await logDrink(ref, ml);
    }

    Widget side(IconData icon, String key, String tooltip, VoidCallback? onTap) => IconButton(
      key: ValueKey(key),
      tooltip: tooltip,
      iconSize: 34,
      color: muted,
      onPressed: onTap,
      icon: Icon(icon),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              drinks.isEmpty
                  ? i18n.drinkToday
                  : i18n.drinkLast(DateFormat.Hm(locale).format(drinks.first.date.toLocal())),
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                side(
                  Icons.remove_rounded,
                  'drink-undo',
                  i18n.drinkUndo,
                  drinks.isEmpty ? null : () => undoDrink(ref),
                ),
                const SizedBox(width: 8),
                _Glass(drunk: drunk, goal: goal, color: color),
                const SizedBox(width: 8),
                side(
                  Icons.add_rounded,
                  'drink-plus',
                  drinkLabel(drinkSizes.first),
                  () => add(drinkSizes.first),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              i18n.drinkOfGoal(goal == 0 ? 0 : (drunk * 100 / goal).round()),
              key: const ValueKey('drink-share'),
              style: theme.textTheme.titleSmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 22),
            Text(
              i18n.drinkQuickAdd,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (index, ml) in drinkSizes.indexed)
                  Expanded(
                    child: InkWell(
                      key: ValueKey('drink-$ml'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => add(ml),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          children: [
                            // The cup grows with the amount
                            Icon(Icons.local_drink_rounded, size: 24 + 6.0 * index, color: color),
                            const SizedBox(height: 4),
                            Text(
                              drinkLabel(ml),
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A round glass with today's amount in the middle and the goal below it; the water rises
/// to the share of the goal
class _Glass extends StatelessWidget {
  final int drunk;
  final int goal;
  final Color color;

  const _Glass({required this.drunk, required this.goal, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final share = goal == 0 ? 0.0 : (drunk / goal).clamp(0.0, 1.0);
    return SizedBox.square(
      key: const ValueKey('drink-glass'),
      dimension: 210,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, level, child) => CustomPaint(
          painter: _GlassPainter(level: level, color: color),
          child: child,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RollingNumber(
                '$drunk',
                key: const ValueKey('drink-today'),
                style: theme.textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1,
                ),
              ),
              Text('ml', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(drinkLabel(goal), style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  final double level;
  final Color color;

  const _GlassPainter({required this.level, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 3;
    final circle = Rect.fromCircle(center: center, radius: radius);

    // The water: the lower part of the circle up to the level
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    final top = circle.bottom - circle.height * level;
    canvas.drawRect(
      Rect.fromLTRB(circle.left, top, circle.right, circle.bottom),
      Paint()..color = color.withValues(alpha: 0.28),
    );
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.level != level || old.color != color;
}

/// A round cup button beside the meal button of the Nutrition tab
class DrinkButton extends StatelessWidget {
  const DrinkButton({super.key});

  @override
  Widget build(BuildContext context) {
    final color = VizColors.categorical[0];
    return Tooltip(
      message: AppLocalizations.of(context).drinkAdd,
      child: Material(
        color: color.withValues(alpha: 0.16),
        shape: const CircleBorder(),
        child: InkWell(
          key: const ValueKey('drink-add'),
          customBorder: const CircleBorder(),
          onTap: () => showDrinkSheet(context),
          child: SizedBox.square(
            dimension: 52,
            child: Icon(Icons.local_drink_rounded, color: color),
          ),
        ),
      ),
    );
  }
}
