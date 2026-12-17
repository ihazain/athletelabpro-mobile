import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wger/core/widgets/rolling_number.dart';

Widget _app(String text) => MaterialApp(home: Center(child: RollingNumber(text)));

void main() {
  testWidgets('rolls from zero on appearance and ends as plain text', (tester) async {
    await tester.pumpWidget(_app('723'));
    await tester.pump(const Duration(milliseconds: 100));
    // While rolling the digits move over the hidden resting number
    expect(
      find.descendant(of: find.byType(RollingNumber), matching: find.byType(Opacity)),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(RollingNumber), matching: find.byType(Opacity)),
      findsNothing,
    );
    expect(find.text('723'), findsOneWidget);
  });

  testWidgets('a value that arrives while the first roll runs settles on it', (tester) async {
    await tester.pumpWidget(_app('0'));
    await tester.pumpWidget(_app('723'));
    await tester.pumpAndSettle();
    expect(find.text('723'), findsOneWidget);
  });

  testWidgets('a changed value rolls and settles on the new number', (tester) async {
    await tester.pumpWidget(_app('250'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(_app('500'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(of: find.byType(RollingNumber), matching: find.byType(Opacity)),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(find.text('500'), findsOneWidget);
  });

  testWidgets('without motion the number is shown right away', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _app('42'),
      ),
    );
    expect(find.text('42'), findsOneWidget);
  });

  testWidgets('in a row aligned on the baseline the neighbours stay put while it rolls', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              RollingNumber('52', style: TextStyle(fontSize: 32)),
              Text('/100'),
            ],
          ),
        ),
      ),
    );
    final offsets = <Offset>[];
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      offsets.add(tester.getTopLeft(find.text('/100')));
    }
    await tester.pumpAndSettle();
    final rest = tester.getTopLeft(find.text('/100'));
    expect(offsets, everyElement(rest));
  });
}
