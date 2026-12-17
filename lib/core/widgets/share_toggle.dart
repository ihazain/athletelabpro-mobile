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

import 'package:material_ui/material_ui.dart';
import 'package:wger/theme/theme.dart';

/// Sharing with the coaches as one centred pill: the people icon and the label, blue with a
/// tick when on. One tap switches it.
class ShareToggle extends StatelessWidget {
  final bool value;
  final String label;

  /// Null while the setting cannot be changed
  final ValueChanged<bool>? onChanged;

  /// A short line under the pill, e.g. when the choice could not be saved
  final String? error;

  /// Over the page above the nav bar: a solid fill and a soft shadow
  final bool floating;

  const ShareToggle({
    required this.value,
    required this.label,
    required this.onChanged,
    this.error,
    this.floating = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const blue = wgerPrimaryButtonColor;
    final foreground = value ? blue : scheme.onSurfaceVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Semantics(
            toggled: value,
            button: true,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: onChanged == null ? null : () => onChanged!(!value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.fromLTRB(14, 9, 16, 9),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      value
                          ? blue.withValues(
                              alpha: theme.brightness == Brightness.dark ? 0.22 : 0.1,
                            )
                          : Colors.transparent,
                      floating ? scheme.surface : Colors.transparent,
                    ),
                    boxShadow: floating
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 18,
                              spreadRadius: -6,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : null,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: value ? blue.withValues(alpha: 0.5) : scheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: Icon(
                          value ? Icons.check_circle_rounded : Icons.people_alt_outlined,
                          key: ValueKey(value),
                          size: 18,
                          color: foreground,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              error!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
      ],
    );
  }
}

/// Sharing as a small pill beside other actions: the people icon and a short word, filled
/// blue when on
class ShareIconToggle extends StatelessWidget {
  final bool value;
  final String label;
  final String tooltip;
  final ValueChanged<bool> onChanged;

  const ShareIconToggle({
    required this.value,
    required this.label,
    required this.tooltip,
    required this.onChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const blue = wgerPrimaryButtonColor;
    final foreground = value ? Colors.white : scheme.onSurfaceVariant;
    return Semantics(
      toggled: value,
      child: Tooltip(
        message: tooltip,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => onChanged(!value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: ShapeDecoration(
                shape: StadiumBorder(
                  side: BorderSide(color: value ? blue : scheme.outlineVariant),
                ),
                color: value ? blue : Colors.transparent,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    value ? Icons.people_alt_rounded : Icons.people_alt_outlined,
                    size: 18,
                    color: foreground,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
