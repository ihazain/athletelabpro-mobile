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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The track behind the segments: a shade off the page
Color pillTrackColor(ThemeData theme) => theme.brightness == Brightness.dark
    ? Colors.white.withValues(alpha: 0.07)
    : Colors.black.withValues(alpha: 0.055);

/// The raised thumb under the chosen segment, in the blue of the selected segmented buttons
Color pillThumbColor(ColorScheme scheme) => scheme.secondaryContainer;

/// Label and icon of the chosen segment on the thumb
Color pillSelectedColor(ColorScheme scheme) => scheme.onSecondaryContainer;

/// The soft shadow that lifts the thumb off the track
BoxShadow pillThumbShadow(bool dark) => BoxShadow(
  color: Colors.black.withValues(alpha: dark ? 0.35 : 0.12),
  blurRadius: 6,
  offset: const Offset(0, 1),
);

/// One segment of a [PillTrack]
class PillSegment {
  final String label;
  final IconData? icon;

  /// The full name for screen readers and as tooltip, when [label] is short
  final String? tooltip;

  /// Key of the tappable segment, for tests
  final Key? key;

  const PillSegment(this.label, {this.icon, this.tooltip, this.key});
}

/// A segmented switch as a pill: a track with a raised thumb under the chosen segment.
/// Only as wide as its segments: each as wide as its label, or all as wide as the longest
/// with [equalWidths], and at least [minSegmentWidth]. [position] runs from 0 to the last
/// index and is fractional while the thumb slides.
class PillTrack extends StatelessWidget {
  final List<PillSegment> segments;
  final double position;
  final ValueChanged<int> onTap;
  final double minSegmentWidth;
  final bool equalWidths;
  final double height;

  const PillTrack({
    super.key,
    required this.segments,
    required this.position,
    required this.onTap,
    this.minSegmentWidth = 116,
    this.equalWidths = true,
    this.height = 36,
  });

  static const double _inset = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final inner = height - 2 * _inset;
    final track = pillTrackColor(theme);
    final thumb = pillThumbColor(scheme);
    final textStyle = (height < 34 ? theme.textTheme.labelMedium : theme.textTheme.labelLarge)
        ?.copyWith(fontWeight: FontWeight.w600);
    var widths = [
      for (final segment in segments)
        math.max(minSegmentWidth, (_labelWidth(context, segment, textStyle) + 24).ceilToDouble()),
    ];
    if (equalWidths) {
      final widest = widths.reduce(math.max);
      widths = [for (final _ in widths) widest];
    }
    // Where the thumb is while it slides between two segments
    final clamped = position.clamp(0.0, segments.length - 1.0);
    final from = clamped.floor();
    final to = math.min(from + 1, segments.length - 1);
    final fraction = clamped - from;
    final thumbLeft = widths.take(from).fold<double>(0, (a, b) => a + b) + fraction * widths[from];
    final thumbWidth = widths[from] + (widths[to] - widths[from]) * fraction;

    return Container(
      padding: const EdgeInsets.all(_inset),
      decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(height / 2)),
      child: SizedBox(
        width: widths.fold<double>(0, (a, b) => a + b),
        height: inner,
        child: Stack(
          children: [
            Positioned(
              left: thumbLeft,
              top: 0,
              bottom: 0,
              width: thumbWidth,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: thumb,
                  borderRadius: BorderRadius.circular(inner / 2),
                  boxShadow: [pillThumbShadow(dark)],
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < segments.length; i++)
                  _Segment(
                    segment: segments[i],
                    width: widths[i],
                    // Full colour under the thumb, fading out while it slides away
                    color: Color.lerp(
                      scheme.onSurfaceVariant,
                      pillSelectedColor(scheme),
                      (1 - (position - i).abs()).clamp(0.0, 1.0),
                    )!,
                    selected: position.round() == i,
                    textStyle: textStyle,
                    radius: inner / 2,
                    onTap: () => onTap(i),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Width of the label and icon of [segment]
double _labelWidth(BuildContext context, PillSegment segment, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(text: segment.label, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width + (segment.icon == null ? 0 : 22);
  painter.dispose();
  return width;
}

class _Segment extends StatelessWidget {
  final PillSegment segment;
  final double width;
  final Color color;
  final bool selected;
  final TextStyle? textStyle;
  final double radius;
  final VoidCallback onTap;

  const _Segment({
    required this.segment,
    required this.width,
    required this.color,
    required this.selected,
    required this.textStyle,
    required this.radius,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget label = Text(
      segment.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textStyle?.copyWith(color: color),
    );
    if (segment.tooltip != null) {
      label = Semantics(label: segment.tooltip, excludeSemantics: true, child: label);
    }
    Widget child = Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        key: segment.key,
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (segment.icon != null) ...[
                Icon(segment.icon, size: 16, color: color),
                const SizedBox(width: 6),
              ],
              Flexible(child: label),
            ],
          ),
        ),
      ),
    );
    if (segment.tooltip != null) {
      child = Tooltip(message: segment.tooltip, child: child);
    }
    return SizedBox(width: width, child: child);
  }
}

/// A [PillTrack] for a choice of [values]: the thumb slides to the chosen one
class PillSegments<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final ValueChanged<T> onChanged;
  final PillSegment Function(T value) segment;
  final double minSegmentWidth;
  final double height;

  const PillSegments({
    super.key,
    required this.values,
    required this.selected,
    required this.onChanged,
    required this.segment,
    this.minSegmentWidth = 44,
    this.height = 32,
  });

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: values.indexOf(selected).toDouble()),
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, position, _) => PillTrack(
        segments: [for (final value in values) segment(value)],
        position: position,
        minSegmentWidth: minSegmentWidth,
        equalWidths: false,
        height: height,
        onTap: (index) => onChanged(values[index]),
      ),
    );
  }
}
