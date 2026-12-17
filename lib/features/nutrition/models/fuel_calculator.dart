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

/// Kinds of training the fuel calculator tells apart
enum FuelSport { cycling, running, swimming, gym, football, triathlon, other }

enum FuelIntensity { easy, moderate, hard, veryHard }

enum FuelGoal { performance, muscleGain, fatLoss, maintenance }

/// When the session is: in about [hours] (0.5 to 3), or already done (null)
typedef FuelTiming = double?;

/// Grams and millilitres around one session
class FuelWindow {
  final int carbs;
  final int protein;
  final int fluid;

  /// Sodium in mg per litre drunk, 0 when water does
  final int sodium;

  const FuelWindow({this.carbs = 0, this.protein = 0, this.fluid = 0, this.sodium = 0});
}

/// What a training day needs: the day's totals and the windows before, during and after
class FuelPlan {
  final int kcal;
  final int carbs;
  final int protein;
  final int fat;
  final int fluid;
  final FuelWindow before;

  /// Per hour of training
  final FuelWindow during;
  final FuelWindow after;

  const FuelPlan({
    required this.kcal,
    required this.carbs,
    required this.protein,
    required this.fat,
    required this.fluid,
    required this.before,
    required this.during,
    required this.after,
  });
}

int _round(double value, int step) => (value / step).round() * step;

bool _isStrength(FuelSport sport) => sport == FuelSport.gym;

/// The day's carbohydrates in g per kg body weight, by how long and hard the session is
double carbsPerKg(FuelSport sport, int minutes, FuelIntensity intensity, FuelGoal goal) {
  double base;
  if (_isStrength(sport)) {
    base = switch (intensity) {
      FuelIntensity.easy => 4,
      FuelIntensity.moderate => 5,
      _ => 6,
    };
  } else if (intensity == FuelIntensity.easy || minutes < 45) {
    base = 4;
  } else if (intensity == FuelIntensity.moderate) {
    base = minutes <= 75 ? 5.5 : 6.5;
  } else if (intensity == FuelIntensity.hard) {
    base = minutes <= 90 ? 7 : 8;
  } else {
    base = minutes > 180 ? 10 : 8.5;
  }
  return switch (goal) {
    FuelGoal.fatLoss => (base - 1).clamp(3, 12),
    FuelGoal.muscleGain => base + 0.5,
    _ => base,
  };
}

/// Sweat in ml per hour, rough by intensity
int sweatPerHour(FuelIntensity intensity) => switch (intensity) {
  FuelIntensity.easy => 400,
  FuelIntensity.moderate => 600,
  FuelIntensity.hard => 800,
  FuelIntensity.veryHard => 1000,
};

/// The plan of a training day for [weight] kg. [timing] is the hours until the session
/// (null when done), [afterHours] how long after it the athlete eats (0.5 to 2).
FuelPlan fuelPlan({
  required double weight,
  required FuelSport sport,
  required int minutes,
  required FuelIntensity intensity,
  required FuelGoal goal,
  FuelTiming timing,
  double afterHours = 0.5,
}) {
  final hours = minutes / 60;
  final strength = _isStrength(sport);
  final hard = intensity.index >= FuelIntensity.hard.index;
  final carbs = carbsPerKg(sport, minutes, intensity, goal) * weight;
  final protein =
      switch (goal) {
        FuelGoal.fatLoss => 2.2,
        FuelGoal.muscleGain => 2.0,
        _ => strength ? 1.8 : 1.6,
      } *
      weight;
  final fat = (goal == FuelGoal.fatLoss ? 0.8 : 1.0) * weight;
  final sweat = sweatPerHour(intensity);

  // Before: 1 to 4 g carbohydrate per kg in the 1 to 4 hours before, a small snack shortly
  // before; a short easy session needs half of it
  final light = intensity == FuelIntensity.easy && minutes < 60;
  final before = switch (timing) {
    null => const FuelWindow(),
    final h when h < 1 => FuelWindow(
      carbs: _round((light ? 0.25 : 0.5) * weight, 5),
      fluid: 250,
    ),
    final h => FuelWindow(
      carbs: _round(h.clamp(1, 3) * (light ? 0.5 : 1) * weight, 5),
      protein: h >= 2 ? _round(0.3 * weight, 5) : 0,
      fluid: _round(6 * weight, 50),
    ),
  };

  // During, per hour: nothing for short sessions, a little for hard ones up to 75 minutes,
  // then 30, 60 and for long hard sessions 90 g
  int duringCarbs;
  if (strength) {
    duringCarbs = minutes > 90 ? 20 : 0;
  } else if (minutes < 45) {
    duringCarbs = 0;
  } else if (minutes <= 75) {
    duringCarbs = hard ? 15 : 0;
  } else if (minutes <= 120) {
    duringCarbs = 30;
  } else if (minutes <= 150) {
    duringCarbs = 60;
  } else {
    duringCarbs = hard ? 90 : 60;
  }
  if (intensity == FuelIntensity.easy) {
    duringCarbs = duringCarbs ~/ 2;
  }
  final during = FuelWindow(
    carbs: _round(duringCarbs.toDouble(), 5),
    fluid: minutes < 30 ? 0 : _round((sweat * 0.8).clamp(0, 800).toDouble(), 50),
    sodium: minutes > 90 || hard ? 500 : 0,
  );

  // After: about 1 g carbohydrate and 0.3 g protein per kg soon after; a meal later makes
  // up for the time in between
  final later = afterHours.clamp(0.5, 2.0);
  final afterCarbs = (hard && minutes >= 90 ? 1.2 : (light ? 0.8 : 1.0)) * (0.8 + 0.4 * later);
  final after = FuelWindow(
    carbs: _round(afterCarbs * weight, 5),
    protein: _round((later >= 2 ? 0.4 : 0.3) * weight, 5),
    // What the session took and drinking during it did not give back, and half again
    fluid: _round(1.5 * (sweat - during.fluid) * hours + 250, 50),
  );

  final fluid = _round(35 * weight + sweat * hours, 100);
  return FuelPlan(
    kcal: _round(carbs * 4 + protein * 4 + fat * 9, 10),
    carbs: _round(carbs, 5),
    protein: _round(protein, 5),
    fat: _round(fat, 5),
    fluid: fluid,
    before: before,
    during: during,
    after: after,
  );
}

/// Energy in kcal and fluid in ml for today, a rest day when [minutes] is 0
({int kcal, int fluid}) dailyTargets(double weight, int minutes) {
  final trained = minutes > 0;
  final plan = fuelPlan(
    weight: weight,
    sport: trained ? FuelSport.gym : FuelSport.other,
    minutes: minutes,
    intensity: trained ? FuelIntensity.moderate : FuelIntensity.easy,
    goal: FuelGoal.performance,
  );
  return (kcal: plan.kcal, fluid: plan.fluid);
}

/// Energy per kg body weight and day by the usual load, from rest day to very hard
const _kcalPerKg = {
  FuelIntensity.easy: 30,
  FuelIntensity.moderate: 35,
  FuelIntensity.hard: 40,
  FuelIntensity.veryHard: 45,
};

/// The daily need without a session: energy from body weight and the usual [load], shifted
/// by the [goal]; protein and fat per kg, carbs fill the rest
FuelPlan dailyNeeds({
  required double weight,
  required FuelIntensity load,
  required FuelGoal goal,
}) {
  final factor = switch (goal) {
    FuelGoal.fatLoss => 0.85,
    FuelGoal.muscleGain => 1.1,
    _ => 1.0,
  };
  final kcal = (weight * _kcalPerKg[load]! * factor / 10).round() * 10;
  final protein =
      (weight *
              switch (goal) {
                FuelGoal.fatLoss => 2.0,
                FuelGoal.muscleGain => 1.8,
                FuelGoal.performance => 1.6,
                FuelGoal.maintenance => 1.4,
              })
          .round();
  final fat = (weight * (goal == FuelGoal.fatLoss ? 0.8 : 1.0)).round();
  final carbs = ((kcal - protein * 4 - fat * 9) / 4).round().clamp(0, 2000);
  final fluid = (weight * 35 + FuelIntensity.values.indexOf(load) * 250).round();
  const none = FuelWindow(carbs: 0, protein: 0, fluid: 0);
  return FuelPlan(
    kcal: kcal,
    carbs: carbs,
    protein: protein,
    fat: fat,
    fluid: fluid,
    before: none,
    during: none,
    after: none,
  );
}
