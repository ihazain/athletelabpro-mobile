/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c)  2026 wger Team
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

import 'package:material_ui/material_ui.dart';

/// The main action of a screen, like on the web: a pill with the label first and the icon
/// in a round badge at the end that turns while the button is pressed or hovered.
/// Takes the parameters of [FilledButton.icon].
class CraftButton extends StatefulWidget {
  const CraftButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.style,
    super.key,
  });

  final Widget label;
  final Widget? icon;
  final VoidCallback? onPressed;
  final ButtonStyle? style;

  @override
  State<CraftButton> createState() => _CraftButtonState();
}

class _CraftButtonState extends State<CraftButton> {
  bool _active = false;

  void _set(bool active) {
    if (active != _active) {
      setState(() => _active = active);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final base = FilledButton.styleFrom(
      padding: const EdgeInsetsDirectional.only(start: 18, end: 5),
      shape: const StadiumBorder(),
    );
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: FilledButton(
        style: widget.style == null ? base : widget.style!.merge(base),
        onPressed: widget.onPressed,
        onHover: _set,
        onFocusChange: _set,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: widget.label),
            const SizedBox(width: 10),
            // The badge: a quiet circle in the color of the text, the icon turns
            Builder(
              builder: (context) {
                final color = DefaultTextStyle.of(context).style.color ?? Colors.white;
                return Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.18),
                  ),
                  child: AnimatedRotation(
                    turns: _active ? 0.125 : 0,
                    duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 450),
                    curve: Curves.easeOutBack,
                    child: IconTheme.merge(
                      data: IconThemeData(size: 16, color: color),
                      child: widget.icon ?? const Icon(Icons.north_east),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
