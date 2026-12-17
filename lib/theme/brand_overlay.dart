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

import 'package:material_ui/material_ui.dart';
import 'package:wger/theme/theme.dart';

/// The look of zrlab.pro over the whole app: two soft blue glows in opposite corners
/// and a fine film grain. Both lie on top of the pages, so they stay put during page
/// transitions, and let every touch through.
class BrandOverlay extends StatelessWidget {
  final Widget child;

  const BrandOverlay({required this.child, super.key});

  static const grainLight = 'assets/images/grain-dark.png';
  static const grainDark = 'assets/images/grain-light.png';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        // Its own layer, painted once instead of with every frame of the page below
        RepaintBoundary(
          child: IgnorePointer(
            key: const ValueKey('brand-overlay'),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final vmax = constraints.biggest.longestSide / 100;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    BrandGlow(
                      color: wgerPrimaryColor,
                      opacity: isDark ? 0.10 : 0.06,
                      size: 55 * vmax,
                      top: -20 * vmax,
                      left: -18 * vmax,
                    ),
                    BrandGlow(
                      color: wgerPrimaryButtonColor,
                      opacity: isDark ? 0.07 : 0.04,
                      size: 50 * vmax,
                      bottom: -20 * vmax,
                      right: -16 * vmax,
                    ),
                    // The grain's opacity is part of the texture: an Opacity widget over
                    // the whole screen would cost an extra layer on every frame
                    DecoratedBox(
                      decoration: BoxDecoration(
                        image: DecorationImage(
                          image: AssetImage(isDark ? grainDark : grainLight),
                          repeat: ImageRepeat.repeat,
                          alignment: Alignment.topLeft,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// A blurred disc: a radial gradient that fades to nothing at its edge
class BrandGlow extends StatelessWidget {
  final Color color;
  final double opacity;
  final double size;
  final double? top;
  final double? left;
  final double? right;
  final double? bottom;

  const BrandGlow({
    required this.color,
    required this.opacity,
    required this.size,
    this.top,
    this.left,
    this.right,
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity * 1.6),
              color.withValues(alpha: opacity * 0.6),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ),
        ),
      ),
    );
  }
}
