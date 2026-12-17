import 'package:flutter_test/flutter_test.dart';
import 'package:wger/features/measurements/charts/range.dart';
import 'package:wger/features/measurements/charts/series.dart';
import 'package:wger/features/measurements/widgets/body_weight_trend.dart';

void main() {
  test('the axis spans at least two kilos on half-kilo steps around close values', () {
    final axis = weightAxis([74.3, 74.5]);
    expect(axis.step, 0.5);
    expect(axis.max - axis.min, greaterThanOrEqualTo(2));
    expect(axis.min, lessThanOrEqualTo(74.3));
    expect(axis.max, greaterThanOrEqualTo(74.5));
    expect(axis.min % 0.5, 0);
  });

  test('a wide range gets wider steps and still holds every value', () {
    final axis = weightAxis([68, 79.4]);
    expect(axis.step, 2);
    expect(axis.min, lessThanOrEqualTo(68));
    expect(axis.max, greaterThanOrEqualTo(79.4));
  });

  test('points before the range are left out, the rest oldest first', () {
    final now = DateTime.now();
    final points = [
      MeasurementChartEntry(75, now.subtract(const Duration(days: 1))),
      MeasurementChartEntry(80, now.subtract(const Duration(days: 40))),
      MeasurementChartEntry(74, now.subtract(const Duration(days: 3))),
    ];
    final shown = weightPointsIn(points, ChartRange.lastWeek);
    expect(shown.map((p) => p.value), [74, 75]);
  });
}
