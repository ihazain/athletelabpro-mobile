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

/// A number that rolls its digits like an odometer when it appears or changes; at rest it
/// is a plain [Text]. Other characters (units, separators, signs) stay in place.
class RollingNumber extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final Duration duration;

  const RollingNumber(
    this.text, {
    this.style,
    this.textAlign,
    this.duration = const Duration(milliseconds: 900),
    super.key,
  });

  @override
  State<RollingNumber> createState() => _RollingNumberState();
}

final _digit = RegExp(r'\d');

class _RollingNumberState extends State<RollingNumber> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late String _from;

  @override
  void initState() {
    super.initState();
    // The number rolls up from zero when it appears
    _from = widget.text.replaceAll(_digit, '0');
    if (_from == widget.text) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(RollingNumber old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      // A value that arrives while the first roll runs (still loading) keeps rolling from zero
      _from = _controller.isAnimating ? widget.text.replaceAll(_digit, '0') : old.text;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return Text(
        widget.text,
        style: _tabular(widget.style),
        textAlign: widget.textAlign,
        maxLines: 1,
      );
    }
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) {
        final resting = Text(
          widget.text,
          style: _tabular(widget.style),
          textAlign: widget.textAlign,
          maxLines: 1,
        );
        if (_controller.isCompleted) {
          return resting;
        }
        // Only the digits move: the resting text keeps the size, so the element around the
        // number (a ring, a row, a scaled box) stays exactly where it is
        // The digits are painted over the hidden resting number, outside of the layout:
        // its size and baseline stay those of the resting text, so the row around it does
        // not move while the digits roll
        return CustomPaint(
          foregroundPainter: _RollPainter(
            from: _from,
            to: widget.text,
            t: _curve.value,
            style: style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            textAlign: widget.textAlign,
            scaler: MediaQuery.textScalerOf(context),
          ),
          child: Opacity(opacity: 0, alwaysIncludeSemantics: true, child: resting),
        );
      },
    );
  }

  // Digits of equal width: the number keeps its width while and after it rolls
  static TextStyle _tabular(TextStyle? style) =>
      (style ?? const TextStyle()).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

class _RollPainter extends CustomPainter {
  final String from;
  final String to;
  final double t;
  final TextStyle style;
  final TextAlign? textAlign;
  final TextScaler scaler;

  const _RollPainter({
    required this.from,
    required this.to,
    required this.t,
    required this.style,
    required this.textAlign,
    required this.scaler,
  });

  TextPainter _layout(String text) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final whole = _layout(to);
    final dx = switch (textAlign) {
      TextAlign.center => (size.width - whole.width) / 2,
      TextAlign.right || TextAlign.end => size.width - whole.width,
      _ => 0.0,
    };
    final top = (size.height - whole.height) / 2;
    final height = whole.height;
    // Right-aligned: the ones roll under the ones, even when the length changes
    final start = from.length >= to.length
        ? from.substring(from.length - to.length)
        : from.padLeft(to.length);

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    var x = dx;
    for (var i = 0; i < to.length; i++) {
      final target = to[i];
      final width = _layout(target).width;
      if (!_digit.hasMatch(target)) {
        _layout(target).paint(canvas, Offset(x, top));
      } else {
        final a = _digit.hasMatch(start[i]) ? int.parse(start[i]) : 0;
        // Always forward, like a real counter
        final position = a + (int.parse(target) - a) % 10 * t;
        final low = position.floor();
        final fraction = position - low;
        _layout('${low % 10}').paint(canvas, Offset(x, top - fraction * height));
        _layout('${(low + 1) % 10}').paint(canvas, Offset(x, top + (1 - fraction) * height));
      }
      x += width;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RollPainter old) =>
      old.t != t || old.to != to || old.from != from || old.style != style;
}
