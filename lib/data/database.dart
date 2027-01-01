import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

const String DATABASE_NAME = 'kids_diary';

/// v2 added `month_items.date_uncertain`; v3 added `months.last_export_at` and
/// `months.last_export_kind`.
const int SCHEMA_VERSION = 4;

/// WhatsApp's names as they were when v2 came out, frozen here: a migration must keep meaning
/// what it meant on the day it was written, whatever later code calls a WhatsApp name.
const List<String> _V2_WHATSAPP_NAME_GLOBS = <String>[
  'IMG-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-WA[0-9][0-9][0-9][0-9]*',
  'VID-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-WA[0-9][0-9][0-9][0-9]*',
];

@DataClassName('ChildRow')
class Children extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text()();
}

@DataClassName('MonthRow')
@TableIndex(name: 'months_child_year_month', columns: {#childId, #year, #month}, unique: true)
class Months extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get childId => integer().references(Children, #id)();

  IntColumn get year => integer()();

  IntColumn get month => integer()();

  /// Enum name (MonthStatus), not its index, so reordering the enum can't corrupt rows.
  TextColumn get status => text()();

  TextColumn get outputPath => text().nullable()();

  IntColumn get exportCount => integer().withDefault(const Constant(0))();

  /// ISO-8601 UTC, like [MonthItems.createTimeUtc]; null until the month was first exported.
  TextColumn get lastExportAt => text().nullable()();

  /// Enum name (ExportKind) of the latest export; null until the month was first exported.
  TextColumn get lastExportKind => text().nullable()();
}

@DataClassName('MonthItemRow')
class MonthItems extends Table {
  IntColumn get monthId => integer().references(Months, #id)();

  TextColumn get key => text()();

  /// ISO-8601 UTC, to keep millisecond precision.
  TextColumn get createTimeUtc => text()();

  /// Local day (yyyy-mm-dd) as computed at import, so a later time-zone change can't move items.
  TextColumn get captureDay => text()();

  /// Enum name (MediaKind).
  TextColumn get kind => text()();

  TextColumn get filename => text()();

  IntColumn get width => integer()();

  IntColumn get height => integer()();

  IntColumn get durationMs => integer()();

  TextColumn get scoresJson => text()();

  TextColumn get videoPath => text().nullable()();

  TextColumn get stillPath => text()();

  /// Whether the capture time is a guess the parent should confirm, e.g. from a WhatsApp name.
  BoolColumn get dateUncertain => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {monthId, key};
}

@DataClassName('SlotRow')
class Slots extends Table {
  IntColumn get monthId => integer().references(Months, #id)();

  /// Day of the month.
  IntColumn get day => integer()();

  TextColumn get itemKey => text()();

  IntColumn get startMs => integer()();

  RealColumn get cropX => real()();

  /// Enum name (SlotOrigin).
  TextColumn get origin => text()();

  BoolColumn get isAutomatic => boolean().withDefault(const Constant(false))();

  /// The parent looked at this clip in the day editor.
  BoolColumn get isViewed => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {monthId, day};
}

@DataClassName('DismissedDayRow')
class DismissedDays extends Table {
  IntColumn get monthId => integer().references(Months, #id)();

  /// Day of the month.
  IntColumn get day => integer()();

  @override
  Set<Column<Object>> get primaryKey => {monthId, day};
}

@DriftDatabase(tables: [Children, Months, MonthItems, Slots, DismissedDays])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Opens the on-device database.
  AppDatabase.production() : super(driftDatabase(name: DATABASE_NAME));

  @override
  int get schemaVersion => SCHEMA_VERSION;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await _addDateUncertain(migrator);
      }
      if (from < 3) {
        await _addLastExport(migrator);
      }
      if (from < 4) {
        await _addViewed(migrator);
      }
    },
    beforeOpen: (details) async {
      // SQLite ignores foreign keys unless asked, so months could point at deleted children.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Items imported before v2 were trusted; only a WhatsApp name, which holds just the day it was
  /// sent, makes one uncertain, and not in a done month: that is read-only, so the "?" could
  /// never be cleared. Every other row and value stays as it was.
  ///
  /// drift records the new version only after this returns, so a process killed in between
  /// runs it again on the next start: one transaction, and no second ADD COLUMN, which would
  /// fail and lock the parent out of the diary.
  Future<void> _addDateUncertain(Migrator migrator) {
    return transaction(() async {
      if (!await _hasColumn(monthItems.actualTableName, monthItems.dateUncertain.name)) {
        await migrator.addColumn(monthItems, monthItems.dateUncertain);
      }
      for (final pattern in _V2_WHATSAPP_NAME_GLOBS) {
        await customUpdate(
          'UPDATE month_items SET date_uncertain = 1 WHERE filename GLOB ? '
          "AND month_id IN (SELECT id FROM months WHERE status <> 'done')",
          variables: <Variable<Object>>[Variable.withString(pattern)],
          updates: {monthItems},
        );
      }
    });
  }

  /// Months exported before v3 have no recorded date or kind; both stay null rather than a
  /// guess. Same restart rule as v2: one transaction, each ADD COLUMN behind its guard.
  Future<void> _addLastExport(Migrator migrator) {
    return transaction(() async {
      if (!await _hasColumn(months.actualTableName, months.lastExportAt.name)) {
        await migrator.addColumn(months, months.lastExportAt);
      }
      if (!await _hasColumn(months.actualTableName, months.lastExportKind.name)) {
        await migrator.addColumn(months, months.lastExportKind);
      }
    });
  }

  /// Nobody recorded which days were looked at before v4, so none is marked; days the parent
  /// changed count as checked anyway, through is_automatic. Same restart rule as v2.
  Future<void> _addViewed(Migrator migrator) {
    return transaction(() async {
      if (!await _hasColumn(slots.actualTableName, slots.isViewed.name)) {
        await migrator.addColumn(slots, slots.isViewed);
      }
    });
  }

  Future<bool> _hasColumn(String table, String column) async {
    final columns = await customSelect(
      'SELECT name FROM pragma_table_info(?)',
      variables: <Variable<Object>>[Variable.withString(table)],
    ).get();
    return columns.any((row) => row.read<String>('name') == column);
  }
}
