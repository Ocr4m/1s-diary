import 'dart:async';

import 'package:app/app/providers.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/storage_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

const int CHILD_A = 1;
const int CHILD_B = 2;
const int A_OCTOBER = 1;
const int B_OCTOBER = 2;
const int A_SEPTEMBER = 3;

MonthSummary summaryOf(
  int id,
  int childId,
  int month,
  int bytes, {
  MonthStatus status = MonthStatus.draft,
}) {
  return MonthSummary(
    id: id,
    childId: childId,
    year: 2026,
    month: month,
    status: status,
    filledCount: 3,
    itemCount: 3,
    dayCount: DateUtils.getDaysInMonth(2026, month),
    storageBytes: bytes,
    exportCount: 0,
    filledDays: const <int>{},
  );
}

void main() {
  late FakeMonthRepository repository;

  setUp(() {
    repository = FakeMonthRepository(
      children: const <Child>[
        Child(id: CHILD_A, name: 'Child A'),
        Child(id: CHILD_B, name: 'Child B'),
      ],
      months: <int, List<MonthSummary>>{
        CHILD_A: <MonthSummary>[
          summaryOf(A_OCTOBER, CHILD_A, 10, 340 * BYTES_PER_MB),
          summaryOf(A_SEPTEMBER, CHILD_A, 9, 0, status: MonthStatus.done),
        ],
        CHILD_B: <MonthSummary>[
          summaryOf(B_OCTOBER, CHILD_B, 10, 870 * BYTES_PER_MB, status: MonthStatus.exported),
        ],
      },
    );
  });

  Future<void> pumpStorage(WidgetTester tester) async {
    await tester.pumpWidget(
      testApp(
        overrides: [
          monthRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 5)),
        ],
        home: const StorageScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('storageListsEachChildsMonthWithSize', (tester) async {
    await pumpStorage(tester);

    expect(find.text(en.settingsStorage), findsWidgets);
    expect(find.text(en.storageTotal('1.2 GB')), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('September 2026'), findsOneWidget);
    expect(find.text('Child A'), findsNWidgets(2));
    expect(find.text('340.0 MB'), findsOneWidget);
    expect(find.text('870.0 MB'), findsOneWidget);
    expect(find.text(en.pillShared), findsOneWidget);
    expect(find.text(en.pillDone), findsOneWidget);
    expect(find.text(en.pillReadyToRender), findsOneWidget);
    // October is listed above September.
    expect(
      tester.getTopLeft(find.text('October 2026')).dy,
      lessThan(tester.getTopLeft(find.text('September 2026')).dy),
    );
    // Only the shared row can be finished.
    expect(find.text(en.storageFinish), findsOneWidget);
  });

  testWidgets('finishFromStorageMarksDone', (tester) async {
    await pumpStorage(tester);

    await tester.tap(find.text(en.storageFinish));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(en.monthMarkDone)),
    );
    await tester.pumpAndSettle();

    expect(repository.markedDone, <int>[B_OCTOBER]);
  });

  testWidgets('aFailedFinishFromStorageSaysSo', (tester) async {
    await pumpStorage(tester);
    repository.markDoneFailure = const MonthIsDoneException(B_OCTOBER);

    final logged = await capturingDebugPrint(() async {
      await tester.tap(find.text(en.storageFinish));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.text(en.monthMarkDone)),
      );
      await tester.pumpAndSettle();
    });

    expect(find.text(en.actionFailed), findsOneWidget);
    expect(logged, <String>[
      'Finishing month $B_OCTOBER failed: Month $B_OCTOBER is done and can no longer be edited',
    ]);
    expect(repository.markedDone, isEmpty);
  });

  testWidgets('finishFromStorageCanNotStartAgainWhileItRuns', (tester) async {
    await pumpStorage(tester);
    final marking = repository.markDoneGate = Completer<void>();
    await tester.tap(find.text(en.storageFinish));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(en.monthMarkDone)),
    );
    await tester.pumpAndSettle();

    // Still marking: a second finish would fail on a month that is done by then.
    await tester.tap(find.text(en.storageFinish));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    marking.complete();
    await tester.pumpAndSettle();

    expect(repository.markedDone, <int>[B_OCTOBER]);
  });
}
