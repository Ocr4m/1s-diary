import 'package:app/ui/app_mark.dart';
import 'package:app/ui/share_steps.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  testWidgets('theStepsSaySelectShareAndPickTheAppInThisOrder', (tester) async {
    await tester.pumpWidget(
      testApp(
        overrides: const [],
        home: const Scaffold(body: ShareSteps()),
      ),
    );

    final tops = <double>[
      for (final step in <String>[
        '1. ${en.shareStepSelect}',
        '2. ${en.shareStepShare}',
        '3. ${en.shareStepPickApp}',
      ])
        tester.getTopLeft(find.text(step)).dy,
    ];
    expect(tops, orderedEquals(<double>[...tops]..sort()));
    expect(find.byIcon(Icons.share), findsOneWidget);
    expect(find.byType(AppMark), findsOneWidget);
  });

  testWidgets('theStepsFitANarrowScreenWithLargeText', (tester) async {
    await tester.pumpWidget(
      testApp(
        overrides: const [],
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(child: SizedBox(width: 260, child: ShareSteps())),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
