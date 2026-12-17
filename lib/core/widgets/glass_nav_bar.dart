/*
 * This file is part of wger Workout Manager <https://github.com/wger-project>.
 * Copyright (c) 2020 - 2026 wger Team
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

import 'dart:ui';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/pill_segments.dart';

class GlassNavItem {
  final FaIconData icon;
  final String label;

  /// Drawn larger, for orientation (home)
  final bool prominent;

  const GlassNavItem(this.icon, this.label, {this.prominent = false});
}

/// The bottom navigation as a compact floating pill in the look of the pill switches
/// ([PillTrack]): a track over the blurred page, centred and only as wide as its items.
/// The blue thumb sits behind the current item and slides to the next one.
class GlassNavBar extends StatelessWidget {
  final List<GlassNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// A separate round button beside the bar (the "+" with further places)
  final Widget? trailing;

  const GlassNavBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.trailing,
    super.key,
  });

  static const double height = 50;

  /// The same gap on every side between the bar and the thumb, as the track of the
  /// segmented controls on the web (alp-seg); both are full pills around one centre
  static const double inset = 4;

  /// The thumb is a full pill as well
  static const double thumbRadius = (height - 2 * inset) / 2;

  /// Width of one item: the icons sit close together instead of spread over the screen
  static const double itemWidth = 58;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: height,
              width: items.length * itemWidth + 2 * inset,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(height / 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.14),
                      blurRadius: 30,
                      spreadRadius: -10,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(height / 2),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: DecoratedBox(
                      key: const ValueKey('glass-nav-bar'),
                      decoration: BoxDecoration(
                        // The track of the pill switches over the page, which shows through
                        color: Color.alphaBlend(
                          pillTrackColor(theme),
                          scheme.surface,
                        ).withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(height / 2),
                        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.35)),
                      ),
                      child: Stack(
                        children: [
                          // The thumb behind the current item
                          AnimatedPositioned(
                            key: const ValueKey('glass-nav-thumb'),
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeOutBack,
                            left: inset + selectedIndex.clamp(0, items.length - 1) * itemWidth,
                            top: inset,
                            bottom: inset,
                            width: itemWidth,
                            child: AnimatedOpacity(
                              opacity: selectedIndex < 0 ? 0 : 1,
                              duration: const Duration(milliseconds: 180),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: pillThumbColor(scheme),
                                  borderRadius: BorderRadius.circular(thumbRadius),
                                  boxShadow: [pillThumbShadow(isDark)],
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            left: inset,
                            right: inset,
                            child: Row(
                              children: [
                                for (final (index, item) in items.indexed)
                                  SizedBox(
                                    width: itemWidth,
                                    child: _NavButton(
                                      key: ValueKey('glass-nav-$index'),
                                      item: item,
                                      selected: index == selectedIndex,
                                      color: index == selectedIndex
                                          ? pillSelectedColor(scheme)
                                          : scheme.onSurfaceVariant,
                                      onTap: () => onSelected(index),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

/// A round button in the bar's glass, e.g. the "+" beside it; [selected] fills it blue
class GlassNavButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  /// A small dot for something new behind the button
  final bool badge;

  const GlassNavButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
    this.badge = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    const size = GlassNavBar.height;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.14),
                      blurRadius: 30,
                      spreadRadius: -10,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? pillThumbColor(scheme)
                            : Color.alphaBlend(
                                pillTrackColor(theme),
                                scheme.surface,
                              ).withValues(alpha: 0.9),
                        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.35)),
                      ),
                      child: Icon(
                        icon,
                        size: 24,
                        color: selected ? pillSelectedColor(scheme) : scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
              if (badge)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    key: const ValueKey('glass-nav-more-badge'),
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: scheme.error,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.surface, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final GlassNavItem item;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.selected,
    required this.color,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: Tooltip(
        message: item.label,
        // No ripple or highlight: the thumb shows the selection
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Center(
            // A box of one size, so wide and narrow glyphs look alike; home a bit larger
            child: SizedBox.square(
              dimension: item.prominent ? 26 : 22,
              child: Center(
                child: AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: FaIcon(item.icon, color: color, size: item.prominent ? 22 : 18),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
