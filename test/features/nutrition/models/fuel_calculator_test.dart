import 'package:flutter_test/flutter_test.dart';
import 'package:wger/features/nutrition/models/fuel_calculator.dart';

void main() {
  FuelPlan plan({
    FuelSport sport = FuelSport.cycling,
    int minutes = 120,
    FuelIntensity intensity = FuelIntensity.hard,
    FuelGoal goal = FuelGoal.performance,
    double? timing = 2,
  }) => fuelPlan(
    weight: 75,
    sport: sport,
    minutes: minutes,
    intensity: intensity,
    goal: goal,
    timing: timing,
  );

  test('a two hour hard ride: 8 g/kg carbohydrates, 30 g per hour during, sodium', () {
    final p = plan();
    expect(p.carbs, 600);
    expect(p.protein, 120);
    expect(p.fat, 75);
    expect(p.kcal, 3560);
    expect(p.before.carbs, 150);
    expect(p.during.carbs, 30);
    expect(p.during.sodium, 500);
    expect(p.after.carbs, 90);
    expect(p.after.protein, 25);
  });

  test('short and easy needs nothing during, a done session nothing before', () {
    final p = plan(minutes: 30, intensity: FuelIntensity.easy, timing: null);
    expect(p.carbs, 300);
    expect(p.during.carbs, 0);
    expect(p.during.sodium, 0);
    expect(p.before.carbs, 0);
  });

  test('the gym stays at moderate carbohydrates, fat loss lowers them and raises protein', () {
    expect(carbsPerKg(FuelSport.gym, 90, FuelIntensity.veryHard, FuelGoal.performance), 6);
    final loss = plan(sport: FuelSport.gym, minutes: 60, goal: FuelGoal.fatLoss);
    expect(loss.carbs, 375);
    expect(loss.protein, 165);
  });

  test('half an hour before only a small snack, very long hard sessions up to 90 g an hour', () {
    expect(plan(timing: 0.5).before.carbs, 40);
    expect(plan(minutes: 240, intensity: FuelIntensity.veryHard).during.carbs, 90);
    expect(plan(minutes: 240, intensity: FuelIntensity.veryHard).carbs, 750);
  });

  test('a meal two hours after makes up for the time in between', () {
    FuelWindow after(double hours) => fuelPlan(
      weight: 75,
      sport: FuelSport.running,
      minutes: 60,
      intensity: FuelIntensity.moderate,
      goal: FuelGoal.performance,
      afterHours: hours,
    ).after;
    expect(after(0.5).carbs, 75);
    expect(after(0.5).protein, 25);
    expect(after(2).carbs, 120);
    expect(after(2).protein, 30);
  });

  test('the day without a session comes from body weight, usual load and goal', () {
    final normal = dailyNeeds(weight: 75, load: FuelIntensity.moderate, goal: FuelGoal.performance);
    expect(normal.kcal, 2630);
    expect(normal.protein, 120);
    expect(normal.fat, 75);
    expect(normal.carbs, 369);
    expect(normal.fluid, 2875);

    final cut = dailyNeeds(weight: 75, load: FuelIntensity.easy, goal: FuelGoal.fatLoss);
    expect(cut.kcal, 1910);
    expect(cut.protein, 150);
    expect(cut.fat, 60);
    expect(cut.carbs, 193);
  });
}
