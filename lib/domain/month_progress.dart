import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_plan.dart';

/// Where one day stands: [filled] has an item, [open] can still get one, [leftEmpty] was
/// cleared on purpose, [toCome] has not happened yet.
enum DayPhase { filled, open, leftEmpty, toCome }

/// A filled day stays filled even if borrowed from the future; a cleared day stays cleared
/// even in the past, so the parent's decision is never reported as "open".
DayPhase dayPhase({
  required LocalDate day,
  required LocalDate today,
  required bool filled,
  required bool leftEmpty,
}) {
  if (filled) {
    return DayPhase.filled;
  }
  if (leftEmpty) {
    return DayPhase.leftEmpty;
  }
  return day.compareTo(today) > 0 ? DayPhase.toCome : DayPhase.open;
}

/// A month whose last day is today is not over: that day can still get a clip.
bool isMonthOver(int year, int month, LocalDate today) {
  final lastDay = LocalDate(year, month, LocalDate.daysInMonth(year, month));
  return lastDay.compareTo(today) < 0;
}

({int open, int toCome}) dayCounts({
  required int year,
  required int month,
  required Set<int> filledDays,
  required Set<int> leftEmptyDays,
  required LocalDate today,
}) {
  var open = 0;
  var toCome = 0;
  for (final day in LocalDate.monthDays(year, month)) {
    final phase = dayPhase(
      day: day,
      today: today,
      filled: filledDays.contains(day.day),
      leftEmpty: leftEmptyDays.contains(day.day),
    );
    if (phase == DayPhase.open) {
      open++;
    } else if (phase == DayPhase.toCome) {
      toCome++;
    }
  }
  return (open: open, toCome: toCome);
}

/// Days of [summary]'s month that can still get an item, as of [today].
int openDaysOf(MonthSummary summary, LocalDate today) {
  return dayCounts(
    year: summary.year,
    month: summary.month,
    filledDays: summary.filledDays,
    leftEmptyDays: summary.leftEmptyDays,
    today: today,
  ).open;
}

/// The state shown in a child's row, shared by the home cards and the storage list.
ChildMonthState monthStateOf(MonthSummary summary, LocalDate today) {
  return childMonthState(
    status: summary.status,
    monthOver: isMonthOver(summary.year, summary.month, today),
    openDays: openDaysOf(summary, today),
  );
}

enum ChildMonthState { done, shared, rendered, readyToRender, daysOpen, allFilled }

ChildMonthState childMonthState({
  required MonthStatus status,
  required bool monthOver,
  required int openDays,
}) {
  if (status == MonthStatus.done) {
    return ChildMonthState.done;
  }
  if (status == MonthStatus.exported) {
    return ChildMonthState.shared;
  }
  if (status == MonthStatus.rendered) {
    return ChildMonthState.rendered;
  }
  if (monthOver) {
    return ChildMonthState.readyToRender;
  }
  return openDays > 0 ? ChildMonthState.daysOpen : ChildMonthState.allFilled;
}

enum MonthPrimaryAction { preview, create, watch }

/// Watching needs the render file: a shared month whose file is gone offers to create again.
MonthPrimaryAction monthPrimaryAction({
  required MonthStatus status,
  required bool hasRender,
  required bool monthOver,
}) {
  final hasVideo = status == MonthStatus.rendered || status == MonthStatus.exported;
  if (hasVideo && hasRender) {
    return MonthPrimaryAction.watch;
  }
  return monthOver ? MonthPrimaryAction.create : MonthPrimaryAction.preview;
}

/// One thumbnail of the month strip; [stillPath] and [cropX], the side of it the video keeps,
/// are set only for filled days.
class StripCell {
  const StripCell({required this.day, required this.stillPath, required this.phase, this.cropX});

  final int day;
  final String? stillPath;
  final DayPhase phase;
  final double? cropX;
}

List<StripCell> monthStrip(MonthPlan plan, LocalDate today) {
  final cells = <StripCell>[];
  for (final day in plan.days) {
    final slot = plan.slots[day];
    final phase = dayPhase(
      day: day,
      today: today,
      filled: slot != null,
      leftEmpty: plan.dismissedDays.contains(day),
    );
    if (phase == DayPhase.toCome) {
      continue;
    }
    cells.add(
      StripCell(
        day: day.day,
        stillPath: slot == null ? null : plan.items[slot.itemKey]?.stillPath,
        phase: phase,
        cropX: slot?.cropX,
      ),
    );
  }
  return cells;
}
