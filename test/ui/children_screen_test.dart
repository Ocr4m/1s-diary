import 'package:app/app/providers.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/ui/children_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late FakeMonthRepository repository;

  setUp(() {
    repository = FakeMonthRepository(children: const <Child>[Child(id: 1, name: 'Child A')]);
  });

  Future<void> pumpChildren(WidgetTester tester, {Locale? locale}) async {
    await tester.pumpWidget(
      testApp(
        overrides: [monthRepositoryProvider.overrideWithValue(repository)],
        locale: locale,
        home: const ChildrenScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('childrenScreenSpeaksGerman', (tester) async {
    await pumpChildren(tester, locale: const Locale('de'));
    expect(find.text('Kinder'), findsOneWidget);
    expect(find.text('Kind hinzufügen'), findsOneWidget);

    await tester.tap(find.text('Kind hinzufügen'));
    await tester.pumpAndSettle();
    expect(find.text('Abbrechen'), findsOneWidget);
    expect(find.text('Hinzufügen'), findsOneWidget);
  });

  testWidgets('addChild', (tester) async {
    await pumpChildren(tester);
    expect(find.text('Child A'), findsOneWidget);

    await tester.tap(find.text('Add child'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Child B');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(repository.addedChildren, <String>['Child B']);
    expect(find.text('Child B'), findsOneWidget);
  });

  testWidgets('addChildTrimsAndRejectsBlankNames', (tester) async {
    await pumpChildren(tester);

    await tester.tap(find.text('Add child'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(repository.addedChildren, isEmpty);

    await tester.enterText(find.byType(TextField), '  Child B  ');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(repository.addedChildren, <String>['Child B']);
  });

  testWidgets('tappingAChildRenamesIt', (tester) async {
    await pumpChildren(tester);

    await tester.tap(find.text('Child A'));
    await tester.pumpAndSettle();
    expect(find.text('Rename child'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Anna  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.renamed, <(int, String)>[(1, 'Anna')]);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('Child A'), findsNothing);
  });

  testWidgets('aFailedLoadOffersRetryWithoutRawErrorText', (tester) async {
    repository.childrenFailure = Exception('SqliteException: disk I/O error');
    final logged = await capturingDebugPrint(() => pumpChildren(tester));

    expect(find.text("Couldn't load the children."), findsOneWidget);
    expect(find.textContaining('disk I/O'), findsNothing);
    expect(logged.join('\n'), contains('disk I/O error'));

    repository.childrenFailure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Child A'), findsOneWidget);
  });

  testWidgets('aFailedAddSaysSo', (tester) async {
    await pumpChildren(tester);
    repository.childWriteFailure = Exception('SqliteException: disk I/O error');

    final logged = await capturingDebugPrint(() async {
      await tester.tap(find.text('Add child'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Child B');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
    });

    expect(tester.takeException(), isNull);
    expect(find.text(en.actionFailed), findsOneWidget);
    expect(logged.single, contains('disk I/O error'));
    expect(find.text('Child B'), findsNothing);
  });

  testWidgets('aFailedRenameSaysSo', (tester) async {
    await pumpChildren(tester);
    repository.childWriteFailure = Exception('SqliteException: disk I/O error');

    final logged = await capturingDebugPrint(() async {
      await tester.tap(find.text('Child A'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Anna');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    });

    expect(tester.takeException(), isNull);
    expect(find.text(en.actionFailed), findsOneWidget);
    expect(logged.single, contains('disk I/O error'));
    expect(find.text('Child A'), findsOneWidget);
  });
}
