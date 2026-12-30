import 'package:app/data/database.dart';
import 'package:flutter/foundation.dart';

/// One open month as it was stored: its row and the rows of its plan.
typedef SnapshotMonth = ({
  MonthRow row,
  List<MonthItemRow> items,
  List<SlotRow> slots,
  List<DismissedDayRow> dismissedDays,
});

/// The open months of some children as they were stored, for undoing an action exactly.
///
/// Holds drift's row classes rather than domain objects or maps: they carry every column, also
/// ones a later schema adds, so a restore can write back what was there without a mapping that
/// could forget one. They are immutable, and so is every collection here, so a snapshot taken
/// before an action cannot be changed by it.
@immutable
class MonthsSnapshot {
  MonthsSnapshot({required Set<int> childIds, required Iterable<SnapshotMonth> months})
    : childIds = Set<int>.unmodifiable(childIds),
      months = List<SnapshotMonth>.unmodifiable(<SnapshotMonth>[
        for (final month in months)
          (
            row: month.row,
            items: List<MonthItemRow>.unmodifiable(month.items),
            slots: List<SlotRow>.unmodifiable(month.slots),
            dismissedDays: List<DismissedDayRow>.unmodifiable(month.dismissedDays),
          ),
      ]);

  /// The children whose open months this covers; a restore leaves every other child alone.
  final Set<int> childIds;

  /// Each month of [childIds] that was not done, with its plan rows.
  final List<SnapshotMonth> months;
}
