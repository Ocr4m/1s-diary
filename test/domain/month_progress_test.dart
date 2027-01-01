import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/month_progress.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

const LocalDate today = LocalDate(2026, 11, 9);

void main() {
  test('aFutureDayIsToComeAndTodayIsOpen', () {
    expect(
      dayPhase(day: LocalDate(2026, 11, 10), today: today, filled: false, leftEmpty: false),
      DayPhase.toCome,
    );
    expect(dayPhase(day: today, today: today, filled: false, leftEmpty: false), DayPhase.open);
  });

  test('aClearedDayIsLeftEmptyEvenInThePast', () {
    expect(
      dayPhase(day: LocalDate(2026, 11, 3), today: today, filled: false, leftEmpty: true),
      DayPhase.leftEmpty,
    );
  });

  test('aFilledFutureDayIsFilled', () {
    expect(
      dayPhase(day: LocalDate(2026, 11, 20), today: today, filled: true, leftEmpty: false),
      DayPhase.filled,
    );
  });

  test('aMonthIsOverOnlyAfterItsLastDay', () {
    expect(isMonthOver(2026, 11, LocalDate(2026, 11, 30)), isFalse);
    expect(isMonthOver(2026, 11, LocalDate(2026, 12, 1)), isTrue);
    expect(isMonthOver(2026, 10, today), isTrue);
  });

  test('dayCountsSkipLeftEmptyAndFutureDays', () {
    expect(
      dayCounts(year: 2026, month: 11, filledDays: {1, 2, 6, 7}, leftEmptyDays: {4}, today: today),
      (open: 4, toCome: 21),
    );
  });

  test('statePrecedenceFollowsTheSpec', () {
    expect(
      childMonthState(status: MonthStatus.done, monthOver: true, openDays: 3),
      ChildMonthState.done,
    );
    expect(
      childMonthState(status: MonthStatus.exported, monthOver: true, openDays: 0),
      ChildMonthState.shared,
    );
    expect(
      childMonthState(status: MonthStatus.rendered, monthOver: false, openDays: 2),
      ChildMonthState.rendered,
    );
    expect(
      childMonthState(status: MonthStatus.draft, monthOver: true, openDays: 2),
      ChildMonthState.readyToRender,
    );
    expect(
      childMonthState(status: MonthStatus.draft, monthOver: false, openDays: 2),
      ChildMonthState.daysOpen,
    );
    expect(
      childMonthState(status: MonthStatus.draft, monthOver: false, openDays: 0),
      ChildMonthState.allFilled,
    );
  });

  test('primaryActionFollowsTheMonth', () {
    expect(
      monthPrimaryAction(status: MonthStatus.draft, hasRender: false, monthOver: false),
      MonthPrimaryAction.preview,
    );
    expect(
      monthPrimaryAction(status: MonthStatus.draft, hasRender: false, monthOver: true),
      MonthPrimaryAction.create,
    );
    expect(
      monthPrimaryAction(status: MonthStatus.exported, hasRender: true, monthOver: true),
      MonthPrimaryAction.watch,
    );
    expect(
      monthPrimaryAction(status: MonthStatus.exported, hasRender: false, monthOver: true),
      MonthPrimaryAction.create,
    );
  });

  test('stripListsDaysUpToTodayWithStills', () {
    final photo = item('p1', DateTime.utc(2026, 11, 1, 10), MediaKind.photo);
    final plan = MonthPlan(
      year: 2026,
      month: 11,
      items: {photo.key: photo},
      captureDays: {photo.key: LocalDate(2026, 11, 1)},
      slots: {
        LocalDate(2026, 11, 1): DaySlot(
          day: LocalDate(2026, 11, 1),
          itemKey: photo.key,
          startMs: 0,
          cropX: 0.8,
          origin: SlotOrigin.own,
        ),
      },
      dismissedDays: {LocalDate(2026, 11, 3)},
    );

    final cells = monthStrip(plan, today);

    expect(cells.map((cell) => cell.day), [for (var day = 1; day <= 9; day++) day]);
    expect(cells.first.stillPath, photo.stillPath);
    expect(cells.first.cropX, 0.8);
    expect(cells[1].cropX, isNull);
    expect(cells.first.phase, DayPhase.filled);
    expect(cells[2].phase, DayPhase.leftEmpty);
    expect(cells[2].stillPath, isNull);
    expect(cells[1].phase, DayPhase.open);
  });
}
