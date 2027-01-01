import 'dart:math' as math;

import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/second_picker.dart';

/// How many days beyond a month's edge its clips stay on offer to the neighbouring month's
/// "borrow" list. Older versions also filled empty days within this reach by themselves.
const int BORROW_POOL_RADIUS_DAYS = 2;

const double CENTER_CROP_X = 0.5;

/// A moved item lands at this local hour of its new day: the middle, far from either edge.
const int MOVED_ITEM_HOUR = 12;

/// A moved item lands up to this many seconds after [MOVED_ITEM_HOUR], spread by its key.
const int MOVED_ITEM_SPREAD_SECONDS = 3600;

const int _FNV_OFFSET_BASIS = 0x811c9dc5;
const int _FNV_PRIME = 0x01000193;
const int _UINT32_MASK = 0xffffffff;

enum SlotOrigin { own, borrowed }

enum DayStatus { video, motionPhoto, photo, borrowed, empty }

/// The item chosen for one day, with its start offset and horizontal crop.
class DaySlot {
  const DaySlot({
    required this.day,
    required this.itemKey,
    required this.startMs,
    required this.cropX,
    required this.origin,
    this.isAutomatic = false,
    this.isViewed = false,
  });

  final LocalDate day;
  final String itemKey;
  final int startMs;
  final double cropX;
  final SlotOrigin origin;

  /// True while the slot comes from own-pick (or an older version's auto-borrow) and no parent
  /// edit has touched it.
  final bool isAutomatic;

  /// The parent had this clip open in the day editor long enough to look at it.
  final bool isViewed;

  /// Whether the parent has looked at this day's clip or chosen it, its second or its crop.
  bool get isChecked => isViewed || !isAutomatic;

  DaySlot copyWith({int? startMs, double? cropX, bool? isAutomatic}) {
    return DaySlot(
      day: day,
      itemKey: itemKey,
      startMs: startMs ?? this.startMs,
      cropX: cropX ?? this.cropX,
      origin: origin,
      isAutomatic: isAutomatic ?? this.isAutomatic,
      isViewed: isViewed,
    );
  }
}

class BorrowCandidate {
  const BorrowCandidate({
    required this.item,
    required this.captureDay,
    required this.distanceDays,
    required this.isUsed,
    required this.usedOn,
  });

  final MediaItem item;
  final LocalDate captureDay;
  final int distanceDays;
  final bool isUsed;
  final LocalDate? usedOn;
}

class ItemAlreadyUsedException implements Exception {
  const ItemAlreadyUsedException(this.itemKey, this.usedOn);

  final String itemKey;
  final LocalDate usedOn;

  @override
  String toString() => 'Item $itemKey is already used on $usedOn';
}

/// Which item fills each day of one child's month. Every edit returns a new plan.
class MonthPlan {
  MonthPlan({
    required this.year,
    required this.month,
    required Map<String, MediaItem> items,
    required Map<String, LocalDate> captureDays,
    required Map<LocalDate, DaySlot> slots,
    Set<LocalDate> dismissedDays = const <LocalDate>{},
  }) : assert(
         slots.values.every((slot) => items.containsKey(slot.itemKey)),
         'Every slot must reference a known item',
       ),
       assert(
         slots.values.map((slot) => slot.itemKey).toSet().length == slots.length,
         'An item may fill at most one day',
       ),
       assert(
         slots.entries.every((entry) => entry.key == entry.value.day),
         'Slot keys must match slot days',
       ),
       items = Map<String, MediaItem>.unmodifiable(items),
       captureDays = Map<String, LocalDate>.unmodifiable(captureDays),
       slots = Map<LocalDate, DaySlot>.unmodifiable(slots),
       dismissedDays = Set<LocalDate>.unmodifiable(dismissedDays);

  final int year;
  final int month;
  final Map<String, MediaItem> items;
  final Map<String, LocalDate> captureDays;
  final Map<LocalDate, DaySlot> slots;

  /// Days the parent cleared; automatic filling leaves them empty.
  final Set<LocalDate> dismissedDays;

  List<LocalDate> get days => LocalDate.monthDays(year, month);

  int get filledCount => slots.length;

  int get checkedCount => slots.values.where((slot) => slot.isChecked).length;

  Set<String> get usedKeys => <String>{for (final slot in slots.values) slot.itemKey};

  DayStatus statusOf(LocalDate day) {
    final slot = slots[day];
    if (slot == null) {
      return DayStatus.empty;
    }
    if (slot.origin == SlotOrigin.borrowed) {
      return DayStatus.borrowed;
    }
    switch (items[slot.itemKey]!.kind) {
      case MediaKind.video:
        return DayStatus.video;
      case MediaKind.motionPhoto:
        return DayStatus.motionPhoto;
      case MediaKind.photo:
        return DayStatus.photo;
    }
  }

  List<MediaItem> itemsCapturedOn(LocalDate day) {
    return <MediaItem>[
      for (final entry in items.entries)
        if (captureDays[entry.key] == day) entry.value,
    ];
  }

  /// Unused moving items captured on [day].
  int sparesOn(LocalDate day) {
    return _unusedMovingOn(day, usedKeys).length;
  }

  /// Every item not captured on [target], nearest capture day first, then liveliest.
  List<BorrowCandidate> borrowCandidates(LocalDate target) {
    final usedOn = <String, LocalDate>{for (final slot in slots.values) slot.itemKey: slot.day};
    final candidates = <BorrowCandidate>[
      for (final entry in items.entries)
        if (captureDays[entry.key] != target)
          BorrowCandidate(
            item: entry.value,
            captureDay: captureDays[entry.key]!,
            distanceDays: captureDays[entry.key]!.differenceInDays(target).abs(),
            isUsed: usedOn.containsKey(entry.key),
            usedOn: usedOn[entry.key],
          ),
    ];
    candidates.sort((a, b) {
      final byDistance = a.distanceDays.compareTo(b.distanceDays);
      if (byDistance != 0) {
        return byDistance;
      }
      final byScore = _peakScore(b.item).compareTo(_peakScore(a.item));
      if (byScore != 0) {
        return byScore;
      }
      final byTime = a.item.createTimeUtc.compareTo(b.item.createTimeUtc);
      return byTime != 0 ? byTime : a.item.key.compareTo(b.item.key);
    });
    return candidates;
  }

  MonthPlan assign(LocalDate day, String itemKey) {
    final item = items[itemKey];
    if (item == null) {
      throw ArgumentError.value(itemKey, 'itemKey', 'Unknown item');
    }
    if (day.year != year || day.month != month) {
      throw ArgumentError.value(day, 'day', 'Not in $year-$month');
    }
    if (slots[day]?.itemKey == itemKey) {
      return this;
    }
    for (final slot in slots.values) {
      if (slot.itemKey == itemKey) {
        throw ItemAlreadyUsedException(itemKey, slot.day);
      }
    }
    final next = Map<LocalDate, DaySlot>.of(slots);
    next[day] = _slotFor(day, item, captureDays[itemKey]! == day, isAutomatic: false);
    return _withSlots(next, dismissed: Set<LocalDate>.of(dismissedDays)..remove(day));
  }

  MonthPlan clear(LocalDate day) {
    return _withSlots(
      Map<LocalDate, DaySlot>.of(slots)..remove(day),
      dismissed: Set<LocalDate>.of(dismissedDays)..add(day),
    );
  }

  MonthPlan setStart(LocalDate day, int startMs) {
    final slot = _slotAt(day);
    final clamped = clampStartMs(startMs, items[slot.itemKey]!.durationMs);
    return _withSlots(
      Map<LocalDate, DaySlot>.of(slots)
        ..[day] = slot.copyWith(startMs: clamped, isAutomatic: false),
    );
  }

  MonthPlan setCrop(LocalDate day, double cropX) {
    final slot = _slotAt(day);
    final clamped = math.min(1.0, math.max(0.0, cropX));
    return _withSlots(
      Map<LocalDate, DaySlot>.of(slots)..[day] = slot.copyWith(cropX: clamped, isAutomatic: false),
    );
  }

  /// Adds unseen items and fills days that are still empty; existing slots stay untouched.
  MonthPlan addItems(Iterable<MediaItem> newItems, OffsetAt offsetAt) {
    final mergedItems = Map<String, MediaItem>.of(items);
    final mergedCaptureDays = Map<String, LocalDate>.of(captureDays);
    for (final item in newItems) {
      if (!mergedItems.containsKey(item.key)) {
        mergedItems[item.key] = item;
        mergedCaptureDays[item.key] = localDateOf(item.createTimeUtc, offsetAt);
      }
    }
    final grown = MonthPlan(
      year: year,
      month: month,
      items: mergedItems,
      captureDays: mergedCaptureDays,
      slots: slots,
      dismissedDays: dismissedDays,
    );
    return grown._withSlots(grown._filledSlots());
  }

  /// Adds an item the parent moved to a day of this month: it fills that day when empty, also a
  /// day the parent had cleared, which is then no longer cleared; on a filled day it becomes a
  /// spare. Empty days are then filled as [addItems] fills them. Any older copy of the item must
  /// be removed first with [removeItem].
  MonthPlan addMovedItem(MediaItem moved, OffsetAt offsetAt) {
    final day = localDateOf(moved.createTimeUtc, offsetAt);
    if (items.containsKey(moved.key)) {
      throw ArgumentError.value(moved.key, 'moved', 'Already in $year-$month');
    }
    var grown = MonthPlan(
      year: year,
      month: month,
      items: <String, MediaItem>{...items, moved.key: moved},
      captureDays: <String, LocalDate>{...captureDays, moved.key: day},
      slots: slots,
      dismissedDays: dismissedDays,
    );
    if (dismissedDays.contains(day)) {
      grown = grown.assign(day, moved.key);
    }
    return grown.addItems(const <MediaItem>[], offsetAt);
  }

  /// Drops [itemKey] and its capture day from the month. The day it filled is refilled the way
  /// the month builder fills a day: its next best own item, else it stays empty. Every other day
  /// keeps its item, second and crop. Takes [offsetAt] like [addItems]; the stored capture days
  /// make it unnecessary so far.
  MonthPlan removeItem(String itemKey, OffsetAt offsetAt) {
    if (!items.containsKey(itemKey)) {
      return this;
    }
    final freedDay = slots.values
        .where((slot) => slot.itemKey == itemKey)
        .map((slot) => slot.day)
        .firstOrNull;
    final remaining = MonthPlan(
      year: year,
      month: month,
      items: Map<String, MediaItem>.of(items)..remove(itemKey),
      captureDays: Map<String, LocalDate>.of(captureDays)..remove(itemKey),
      slots: Map<LocalDate, DaySlot>.of(slots)..remove(freedDay),
      dismissedDays: dismissedDays,
    );
    if (freedDay == null) {
      return remaining;
    }
    final own = remaining._bestOwn(freedDay, remaining.usedKeys);
    if (own == null) {
      return remaining;
    }
    return remaining._withSlots(
      Map<LocalDate, DaySlot>.of(remaining.slots)..[freedDay] = _slotFor(freedDay, own, true),
    );
  }

  MonthPlan _withSlots(Map<LocalDate, DaySlot> next, {Set<LocalDate>? dismissed}) {
    return MonthPlan(
      year: year,
      month: month,
      items: items,
      captureDays: captureDays,
      slots: next,
      dismissedDays: dismissed ?? dismissedDays,
    );
  }

  DaySlot _slotAt(LocalDate day) {
    final slot = slots[day];
    if (slot == null) {
      throw StateError('No item is assigned to $day');
    }
    return slot;
  }

  DaySlot _slotFor(LocalDate day, MediaItem item, bool own, {bool isAutomatic = true}) {
    return DaySlot(
      day: day,
      itemKey: item.key,
      startMs: bestStartMs(item.scores, item.durationMs),
      cropX: CENTER_CROP_X,
      origin: own ? SlotOrigin.own : SlotOrigin.borrowed,
      isAutomatic: isAutomatic,
    );
  }

  List<MediaItem> _unusedMovingOn(LocalDate day, Set<String> used) {
    return <MediaItem>[
      for (final item in itemsCapturedOn(day))
        if (item.isMoving && !used.contains(item.key)) item,
    ];
  }

  /// Own pick for each empty day. A day with nothing of its own stays open: borrowing is the
  /// parent's choice, so that clips of one busy day don't line up in the video.
  Map<LocalDate, DaySlot> _filledSlots() {
    final filled = Map<LocalDate, DaySlot>.of(slots);
    _dropBorrowsSupersededByOwnItems(filled);
    final used = <String>{for (final slot in filled.values) slot.itemKey};
    final emptyDays = <LocalDate>[
      for (final day in days)
        if (!filled.containsKey(day) && !dismissedDays.contains(day)) day,
    ];

    for (final day in emptyDays) {
      final own = _bestOwn(day, used);
      if (own != null) {
        filled[day] = _slotFor(day, own, true);
        used.add(own.key);
      }
    }
    return filled;
  }

  /// The best item captured on [day] that no day uses yet.
  MediaItem? _bestOwn(LocalDate day, Set<String> used) {
    final own = <MediaItem>[
      for (final item in itemsCapturedOn(day))
        if (!used.contains(item.key)) item,
    ]..sort(_compareItems);
    return own.firstOrNull;
  }

  /// An automatic borrow gives way once the day has an own item; manual edits stay.
  void _dropBorrowsSupersededByOwnItems(Map<LocalDate, DaySlot> filled) {
    final used = <String>{for (final slot in filled.values) slot.itemKey};
    final superseded = <LocalDate>[
      for (final slot in filled.values)
        if (slot.isAutomatic &&
            slot.origin == SlotOrigin.borrowed &&
            itemsCapturedOn(slot.day).any((item) => !used.contains(item.key)))
          slot.day,
    ];
    superseded.forEach(filled.remove);
  }
}

/// Whether [day], a day outside the month, is close enough to the month's first or last day for
/// the month to borrow an item captured on it.
bool isWithinBorrowReach(LocalDate day, int year, int month) {
  final daysBefore = LocalDate(year, month, 1).differenceInDays(day);
  final daysAfter = day.differenceInDays(
    LocalDate(year, month, LocalDate.daysInMonth(year, month)),
  );
  return (daysBefore > 0 && daysBefore <= BORROW_POOL_RADIUS_DAYS) ||
      (daysAfter > 0 && daysAfter <= BORROW_POOL_RADIUS_DAYS);
}

/// [item] moved by the parent to [day]: its date is no longer a guess, and its time is
/// [MOVED_ITEM_HOUR] local plus up to an hour taken from its key, so it stays inside [day].
/// Without that spread, two clips of one shape and length moved to one day would share an
/// instant and count as one capture (see [MediaItem.isSameCaptureAs]); with it, two keys collide
/// only about once in [MOVED_ITEM_SPREAD_SECONDS] pairs.
MediaItem itemMovedTo(MediaItem item, LocalDate day, OffsetAt offsetAt) {
  final noonAsUtc = DateTime.utc(day.year, day.month, day.day, MOVED_ITEM_HOUR);
  // The offset depends on the instant; asking again at the first guess settles a DST change.
  final firstGuess = noonAsUtc.subtract(offsetAt(noonAsUtc));
  final localNoon = noonAsUtc.subtract(offsetAt(firstGuess));
  return item.copyWith(
    createTimeUtc: localNoon.add(Duration(seconds: _spreadSecondsOf(item.key))),
    dateUncertain: false,
  );
}

/// FNV-1a over the key: unlike [String.hashCode], the same on every run and Dart version, so a
/// moved item keeps its time.
int _spreadSecondsOf(String key) {
  var hash = _FNV_OFFSET_BASIS;
  for (final unit in key.codeUnits) {
    hash = ((hash ^ unit) * _FNV_PRIME) & _UINT32_MASK;
  }
  return hash % MOVED_ITEM_SPREAD_SECONDS;
}

double _peakScore(MediaItem item) {
  return windowScore(item.scores, bestStartMs(item.scores, item.durationMs));
}

/// Kind priority (video, motion photo, photo), then liveliest, then earliest capture.
int _compareItems(MediaItem a, MediaItem b) {
  final byKind = a.kind.index.compareTo(b.kind.index);
  if (byKind != 0) {
    return byKind;
  }
  final byScore = _peakScore(b).compareTo(_peakScore(a));
  if (byScore != 0) {
    return byScore;
  }
  final byTime = a.createTimeUtc.compareTo(b.createTimeUtc);
  return byTime != 0 ? byTime : a.key.compareTo(b.key);
}
