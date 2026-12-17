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

import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/consts.dart';
import 'package:wger/core/formatting/formatting.dart';
import 'package:wger/core/i18n.dart';
import 'package:wger/core/number_input.dart';
import 'package:wger/features/routines/models/repetition_unit.dart';
import 'package:wger/features/routines/models/weight_unit.dart';
import 'package:wger/features/routines/providers/routines_notifier.dart';
import 'package:wger/l10n/generated/app_localizations.dart';

/// Height of the vertical ruler's scale; its pointer line is in the middle
const rulerScaleHeight = 84.0;

/// A number picked on a ruler: the value large on top (tap it to type one), the unit
/// beside it (tap to change), below a scale of ticks to drag with the finger. One tick is
/// one [step]; the ruler snaps to the ticks and clicks lightly on each.
class RulerInput extends StatefulWidget {
  final String label;
  final num? value;
  final num step;
  final num max;
  final ValueChanged<num> onChanged;

  /// The units to choose from (id and name) with the current one, or none
  final List<(int, String)> units;
  final int? unitId;
  final ValueChanged<int>? onUnitChanged;

  /// Vertical: a narrow column with the number at the pointer, for two side by side
  final Axis axis;

  const RulerInput({
    required this.label,
    required this.value,
    required this.step,
    required this.max,
    required this.onChanged,
    this.units = const [],
    this.unitId,
    this.onUnitChanged,
    this.axis = Axis.horizontal,
    super.key,
  });

  /// Distance of two ticks: wide enough that one tick is easy to hit with a finger
  static const double spacing = 14;

  @override
  State<RulerInput> createState() => _RulerInputState();
}

class _RulerInputState extends State<RulerInput> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _offsetOf(widget.value),
  );
  bool _dragging = false;
  num? _last;

  num get _step => widget.step <= 0 ? 1 : widget.step;

  double _offsetOf(num? value) => ((value ?? 0) / _step) * RulerInput.spacing;

  num _valueAt(double offset) {
    final ticks = (offset / RulerInput.spacing).round();
    final value = ticks * _step;
    // Steps like 1.25 add up with float noise, the value keeps 2 decimals at most
    return num.parse(value.clamp(0, widget.max).toStringAsFixed(2));
  }

  @override
  void didUpdateWidget(covariant RulerInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging && widget.value != oldWidget.value && _scroll.hasClients) {
      final target = _offsetOf(widget.value);
      if ((target - _scroll.offset).abs() > 0.5) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) {
            _scroll.jumpTo(target.clamp(0, _scroll.position.maxScrollExtent));
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification && notification.dragDetails != null) {
      _dragging = true;
    }
    if (notification is ScrollUpdateNotification && _dragging) {
      final value = _valueAt(_scroll.offset);
      if (value != _last) {
        _last = value;
        HapticFeedback.selectionClick();
        widget.onChanged(value);
      }
    }
    if (notification is ScrollEndNotification && _dragging) {
      _dragging = false;
      final value = _valueAt(_scroll.offset);
      widget.onChanged(value);
      final snapped = _offsetOf(value);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients && (snapped - _scroll.offset).abs() > 0.5) {
          _scroll.animateTo(
            snapped,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
          );
        }
      });
    }
    return false;
  }

  Future<void> _type(BuildContext context) async {
    final typed = await showDialog<num>(
      context: context,
      builder: (_) => _TypeValueDialog(label: widget.label, value: widget.value),
    );
    if (typed != null) {
      widget.onChanged(min(typed, widget.max));
    }
  }

  Widget _unitLabel(ThemeData theme, String? unitName) {
    final text = Text(
      unitName ?? widget.label,
      style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
    if (widget.units.length > 1 && widget.onUnitChanged != null) {
      return PopupMenuButton<int>(
        key: const ValueKey('ruler-unit'),
        tooltip: widget.label,
        onSelected: widget.onUnitChanged,
        itemBuilder: (context) => [
          for (final (id, name) in widget.units) PopupMenuItem<int>(value: id, child: Text(name)),
        ],
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [text, const Icon(Icons.arrow_drop_down, size: 16)],
        ),
      );
    }
    return text;
  }

  /// Drag of the vertical ruler: the value it started from and how far the finger moved
  num? _dragStart;
  double _dragDistance = 0;

  /// Position of the scale in ticks: the value, or while dragging where the finger is
  double get _position {
    final start = _dragStart;
    if (start != null) {
      return start / _step - _dragDistance / RulerInput.spacing;
    }
    return (widget.value ?? 0) / _step;
  }

  void _onDragStart(DragStartDetails details) {
    _dragStart = widget.value ?? 0;
    _dragDistance = 0;
    _last = _dragStart;
  }

  /// Every [RulerInput.spacing] of finger movement is exactly one step: up raises the
  /// value. No momentum, so the value is where the finger is.
  void _onDragUpdate(DragUpdateDetails details) {
    final start = _dragStart;
    if (start == null) {
      return;
    }
    setState(() => _dragDistance += details.delta.dy);
    final steps = (-_dragDistance / RulerInput.spacing).round();
    final value = num.parse((start + steps * _step).clamp(0, widget.max).toStringAsFixed(2));
    if (value != _last) {
      _last = value;
      HapticFeedback.selectionClick();
      widget.onChanged(value);
    }
  }

  void _onDragEnd([DragEndDetails? details]) {
    setState(() {
      _dragStart = null;
      _dragDistance = 0;
    });
  }

  /// The vertical ruler: ticks on the left, the number at the pointer on the right, the
  /// unit below. It follows the finger directly (a drag, not a scroll view).
  Widget _vertical(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final format = localizedNumberFormat(context);
    final unitName = widget.units.where((u) => u.$1 == widget.unitId).map((u) => u.$2).firstOrNull;
    const height = rulerScaleHeight;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  key: const ValueKey('ruler-scale'),
                  behavior: HitTestBehavior.opaque,
                  // Counted from the touch, so no movement is lost to the drag slop
                  dragStartBehavior: DragStartBehavior.down,
                  onVerticalDragStart: _onDragStart,
                  onVerticalDragUpdate: _onDragUpdate,
                  onVerticalDragEnd: _onDragEnd,
                  onVerticalDragCancel: _onDragEnd,
                  child: ShaderMask(
                    // The scale fades out to the top and bottom
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
                      stops: [0, 0.25, 0.75, 1],
                    ).createShader(rect),
                    blendMode: BlendMode.dstIn,
                    child: CustomPaint(
                      painter: _LiveTicksPainter(
                        position: _position,
                        ticks: (widget.max / _step).floor(),
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
              // The pointer across the scale
              Align(
                child: IgnorePointer(
                  child: Container(
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  key: const ValueKey('ruler-value'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _type(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      widget.value == null ? '–' : format.format(widget.value),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        _unitLabel(theme, unitName),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.axis == Axis.vertical) {
      return _vertical(context);
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final format = localizedNumberFormat(context);
    final unitName = widget.units.where((u) => u.$1 == widget.unitId).map((u) => u.$2).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            InkWell(
              key: const ValueKey('ruler-value'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => _type(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  widget.value == null ? '–' : format.format(widget.value),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            if (widget.units.length > 1 && widget.onUnitChanged != null)
              PopupMenuButton<int>(
                key: const ValueKey('ruler-unit'),
                tooltip: widget.label,
                onSelected: widget.onUnitChanged,
                itemBuilder: (context) => [
                  for (final (id, name) in widget.units)
                    PopupMenuItem<int>(value: id, child: Text(name)),
                ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(unitName ?? widget.label, style: theme.textTheme.titleSmall),
                    const Icon(Icons.arrow_drop_down, size: 18),
                  ],
                ),
              )
            else
              Text(unitName ?? widget.label, style: theme.textTheme.titleSmall),
          ],
        ),
        SizedBox(
          height: 36,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final half = constraints.maxWidth / 2;
              final ticks = (widget.max / _step).floor();
              return Stack(
                alignment: Alignment.center,
                children: [
                  NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: SingleChildScrollView(
                      key: const ValueKey('ruler-scale'),
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      physics: const _NoFlingPhysics(),
                      padding: EdgeInsets.symmetric(horizontal: half),
                      child: CustomPaint(
                        size: Size(ticks * RulerInput.spacing, 36),
                        painter: _TicksPainter(
                          ticks: ticks,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  // The pointer in the middle
                  IgnorePointer(
                    child: Container(
                      width: 3,
                      height: 36,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Typing the number instead of dragging the ruler. It owns its text controller, so the
/// field outlives the dialog's closing animation.
class _TypeValueDialog extends StatefulWidget {
  final String label;
  final num? value;

  const _TypeValueDialog({required this.label, required this.value});

  @override
  State<_TypeValueDialog> createState() => _TypeValueDialogState();
}

class _TypeValueDialogState extends State<_TypeValueDialog> {
  TextEditingController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final value = widget.value;
    _controller ??= TextEditingController(
      text: value == null ? '' : localizedNumberFormat(context).format(value),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      Navigator.of(context).pop(localizedNumberFormat(context).parse(_controller!.text));
    } on FormatException {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final format = localizedNumberFormat(context);
    return AlertDialog(
      title: Text(widget.label),
      content: TextField(
        key: const ValueKey('ruler-typed'),
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [LocalizedDecimalInputFormatter(format.symbols.DECIMAL_SEP)],
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(onPressed: _submit, child: Text(AppLocalizations.of(context).save)),
      ],
    );
  }
}

class _TicksPainter extends CustomPainter {
  final int ticks;
  final Color color;

  _TicksPainter({required this.ticks, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 1.2;
    final strong = Paint()
      ..color = color
      ..strokeWidth = 1.8;
    for (var i = 0; i <= ticks; i++) {
      final x = i * RulerInput.spacing;
      final long = i % 10 == 0;
      final medium = i % 5 == 0;
      final length = long ? 24.0 : (medium ? 16.0 : 9.0);
      canvas.drawLine(
        Offset(x, size.height - length),
        Offset(x, size.height),
        long ? strong : paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TicksPainter oldDelegate) =>
      oldDelegate.ticks != ticks || oldDelegate.color != color;
}

/// Repetitions on a ruler, with the repetition units to choose from
class RepsRuler extends ConsumerWidget {
  final Axis axis;
  final num? value;
  final num? step;
  final RepetitionUnit? unit;
  final ValueChanged<num> onChanged;
  final ValueChanged<RepetitionUnit> onUnitChanged;

  const RepsRuler({
    this.axis = Axis.horizontal,
    required this.value,
    required this.step,
    required this.unit,
    required this.onChanged,
    required this.onUnitChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final units = ref.watch(routineRepetitionUnitProvider).asData?.value ?? <RepetitionUnit>[];
    return RulerInput(
      axis: axis,
      label: i18n.rulerReps,
      value: value,
      step: step ?? 1,
      max: 100,
      onChanged: onChanged,
      // Plain repetitions as the short "Reps", the other units by their name
      units: [
        for (final u in units)
          (
            u.id,
            u.id == REP_UNIT_REPETITIONS_ID
                ? i18n.rulerReps
                : getServerStringTranslation(u.name, context),
          ),
      ],
      unitId: unit?.id,
      onUnitChanged: (id) => onUnitChanged(units.firstWhere((u) => u.id == id)),
    );
  }
}

/// Weight on a ruler, with the weight units to choose from
class WeightRuler extends ConsumerWidget {
  final Axis axis;
  final num? value;
  final num? step;
  final WeightUnit? unit;
  final ValueChanged<num> onChanged;
  final ValueChanged<WeightUnit> onUnitChanged;

  const WeightRuler({
    this.axis = Axis.horizontal,
    required this.value,
    required this.step,
    required this.unit,
    required this.onChanged,
    required this.onUnitChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = AppLocalizations.of(context);
    final units = ref.watch(routineWeightUnitProvider).asData?.value ?? <WeightUnit>[];
    return RulerInput(
      axis: axis,
      label: i18n.weight,
      value: value,
      // One unit per tick; a plan rounding to e.g. 2.5 keeps its step
      step: step ?? 1,
      max: 500,
      onChanged: onChanged,
      units: [for (final u in units) (u.id, getServerStringTranslation(u.name, context))],
      unitId: unit?.id,
      onUnitChanged: (id) => onUnitChanged(units.firstWhere((u) => u.id == id)),
    );
  }
}

/// Moves exactly as far as the finger, no momentum after letting go: a quick swipe on
/// the ruler would otherwise fly dozens of ticks
class _NoFlingPhysics extends ClampingScrollPhysics {
  const _NoFlingPhysics({super.parent});

  @override
  _NoFlingPhysics applyTo(ScrollPhysics? ancestor) =>
      _NoFlingPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) => null;
}

/// The ticks of the vertical ruler around [position] (in ticks): the one at the position
/// sits at the middle, higher values below it, so the scale moves up with the finger
class _LiveTicksPainter extends CustomPainter {
  final double position;
  final int ticks;
  final Color color;

  _LiveTicksPainter({required this.position, required this.ticks, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 1.2;
    final strong = Paint()
      ..color = color
      ..strokeWidth = 1.8;
    final middle = size.height / 2;
    final reach = (middle / RulerInput.spacing).ceil() + 1;
    final first = max(0, position.floor() - reach);
    final last = min(ticks, position.ceil() + reach);
    for (var i = first; i <= last; i++) {
      final y = middle + (i - position) * RulerInput.spacing;
      final long = i % 10 == 0;
      final length = long ? 24.0 : (i % 5 == 0 ? 16.0 : 9.0);
      canvas.drawLine(Offset(0, y), Offset(length, y), long ? strong : paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LiveTicksPainter oldDelegate) =>
      oldDelegate.position != position || oldDelegate.ticks != ticks || oldDelegate.color != color;
}
