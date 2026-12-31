import 'package:app/ui/motion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<AnimationStyle> styleUnder(WidgetTester tester, {required bool reduced}) async {
    late AnimationStyle style;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Builder(
          builder: (context) {
            style = sheetAnimation(context);
            return const SizedBox();
          },
        ),
      ),
    );
    return style;
  }

  testWidgets('sheetAnimationIsOffUnderReducedMotion', (tester) async {
    expect(await styleUnder(tester, reduced: true), AnimationStyle.noAnimation);
  });

  testWidgets('sheetAnimationIsCalmWithMotion', (tester) async {
    final style = await styleUnder(tester, reduced: false);

    expect(style.duration, SHEET_DURATION);
    expect(style.curve, Curves.easeOutCubic);
    expect(style.reverseCurve, Curves.easeInCubic);
  });
}
