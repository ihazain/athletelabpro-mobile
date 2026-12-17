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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The Athlete Lab Pro mark, drawn from the geometry of the website's SVG
/// (`icon-inverse.svg`). [progress] 0 → 1 draws the four lines one after another,
/// like the lanes of the website's hero.
class DrawnLogo extends StatelessWidget {
  final double progress;
  final double size;
  final Color color;

  const DrawnLogo({
    required this.progress,
    this.size = 126,
    this.color = Colors.white,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _LogoPainter(progress: progress, color: color),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  final double progress;
  final Color color;

  _LogoPainter({required this.progress, required this.color});

  // viewBox 286 287 680 680; each line: start, radius, end of the lower stroke, width
  static const _viewBox = Rect.fromLTWH(286, 287, 680, 680);
  static const _lines = [
    (x0: 350.0, top: 339.0, r: 278.0, x1: 490.0, width: 58.0),
    (x0: 490.0, top: 415.0, r: 205.0, x1: 360.0, width: 22.0),
    (x0: 430.0, top: 491.0, r: 131.0, x1: 525.0, width: 22.0),
    (x0: 523.0, top: 567.0, r: 57.0, x1: 415.0, width: 22.0),
  ];

  // Each line starts a bit after the previous one and draws for this share of the time
  static const _stagger = 0.16;
  static const _duration = 1 - _stagger * 3;

  static Path _line(({double x0, double top, double r, double x1, double width}) l) {
    const cx = 645.0;
    return Path()
      ..moveTo(l.x0, l.top)
      ..lineTo(cx, l.top)
      ..arcToPoint(Offset(cx, l.top + 2 * l.r), radius: Radius.circular(l.r))
      ..lineTo(l.x1, l.top + 2 * l.r);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _viewBox.width;
    canvas
      ..scale(scale)
      ..translate(-_viewBox.left, -_viewBox.top)
      // The SVG's transform: skewX(-11) around the centre, then translate(-8 10)
      ..translate(627, 627)
      ..skew(math.tan(-11 * math.pi / 180), 0)
      ..translate(-627, -627)
      ..translate(-8, 10);

    for (var i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      final t = ((progress - i * _stagger) / _duration).clamp(0.0, 1.0);
      if (t == 0) {
        continue;
      }
      final eased = Curves.easeInOutCubic.transform(t);
      final metric = _line(line).computeMetrics().first;
      final part = metric.extractPath(0, metric.length * eased);

      // Soft light around the line while it is drawn, gone once it is complete
      final glow = (1 - t) * 0.7;
      if (glow > 0) {
        canvas.drawPath(
          part,
          Paint()
            ..color = color.withValues(alpha: glow)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = line.width * 1.8
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
        );
      }
      canvas.drawPath(
        part,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = line.width,
      );
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.progress != progress || old.color != color;
}
