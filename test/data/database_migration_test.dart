import 'package:app/data/database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated_migrations/schema.dart';

const String WHATSAPP_PHOTO = 'IMG-20261021-WA0001.jpg';
const String WHATSAPP_VIDEO = 'VID-20261022-WA0007.mp4';

/// Names a v1 database may hold that are not WhatsApp's, near misses included.
const List<String> OTHER_NAMES = <String>[
  'PXL_20261002_084005898.mp4',
  'video.mp4',
  'IMG_20261021_143000.jpg',
  'IMG-20261021-WA.jpg',
  'img-20261021-wa0001.jpg',
];

const List<String> ALL_TABLES = <String>[
  'children',
  'months',
  'month_items',
  'slots',
  'dismissed_days',
];

/// Every row of every table, in insertion order, as column-to-value maps.
Map<String, List<Map<String, Object?>>> snapshot(InitializedSchema schema) {
  return <String, List<Map<String, Object?>>>{
    for (final table in ALL_TABLES)
      table: <Map<String, Object?>>[
        // The v4 column has a test of its own; the older steps' tests compare without it.
        for (final row in schema.rawDatabase.select('SELECT * FROM $table ORDER BY rowid'))
          Map<String, Object?>.of(row)..remove('is_viewed'),
      ],
  };
}

/// Fills a v1 database the way the app wrote it: two children, an open and an exported month.
void fillVersionOne(InitializedSchema schema) {
  final raw = schema.rawDatabase;
  raw.execute("INSERT INTO children (id, name) VALUES (1, 'Mia'), (2, 'Ben')");
  raw.execute(
    'INSERT INTO months (id, child_id, year, month, status, output_path, export_count) VALUES '
    "(1, 1, 2026, 10, 'draft', NULL, 0), "
    "(2, 2, 2026, 10, 'exported', '/renders/2026-10-ben.mp4', 2)",
  );
  final names = <String>[...OTHER_NAMES, WHATSAPP_PHOTO, WHATSAPP_VIDEO];
  for (var index = 0; index < names.length; index++) {
    final name = names[index];
    final isVideo = name.endsWith('.mp4');
    raw.execute(
      'INSERT INTO month_items (month_id, key, create_time_utc, capture_day, kind, filename, '
      'width, height, duration_ms, scores_json, video_path, still_path) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[
        index.isEven ? 1 : 2,
        'sh:${1792475409000 + index}|$name',
        '2026-10-${(index + 2).toString().padLeft(2, '0')}T05:50:09.${index}00Z',
        '2026-10-${(index + 2).toString().padLeft(2, '0')}',
        isVideo ? 'video' : 'photo',
        name,
        1080,
        1920,
        isVideo ? 3000 + index : 0,
        isVideo ? '[0.1,0.25,0.9]' : '[]',
        isVideo ? '/media/$index/video.mp4' : null,
        '/media/$index/still.jpg',
      ],
    );
  }
  raw.execute(
    'INSERT INTO slots (month_id, day, item_key, start_ms, crop_x, origin, is_automatic) VALUES '
    "(1, 2, 'sh:1792475409000|${OTHER_NAMES[0]}', 1250, 0.25, 'own', 0), "
    "(2, 9, 'sh:1792475409007|$WHATSAPP_PHOTO', 0, 0.5, 'borrowed', 1)",
  );
  raw.execute('INSERT INTO dismissed_days (month_id, day) VALUES (1, 4), (2, 30)');
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  test('migrationMarksOnlyWhatsAppNamedItemsUncertain', () async {
    final schema = await verifier.schemaAt(1);
    fillVersionOne(schema);
    final before = snapshot(schema);

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    await db.close();
    final after = snapshot(schema);
    schema.close();

    // Every row stays, every old value stays; only month_items gains the flag. The database
    // always migrates on to the current version, so the months' v3 columns are set aside here
    // and covered by the v2-to-v3 test.
    for (final row in after['months']!) {
      row.remove('last_export_at');
      row.remove('last_export_kind');
    }
    for (final table in ALL_TABLES.where((table) => table != 'month_items')) {
      expect(after[table], before[table], reason: table);
    }
    final items = after['month_items']!;
    expect(items, hasLength(before['month_items']!.length));
    for (var index = 0; index < items.length; index++) {
      final row = Map<String, Object?>.of(items[index]);
      final flag = row.remove('date_uncertain');
      expect(row, before['month_items']![index]);
      final name = row['filename'];
      expect(flag, name == WHATSAPP_PHOTO || name == WHATSAPP_VIDEO ? 1 : 0, reason: '$name');
    }
  });

  // A done month is read-only, so a "?" there could never be cleared.
  test('migrationLeavesWhatsAppNamedItemsInADoneMonthTrusted', () async {
    final schema = await verifier.schemaAt(1);
    fillVersionOne(schema);
    final raw = schema.rawDatabase;
    raw.execute(
      'INSERT INTO months (id, child_id, year, month, status, output_path, export_count) '
      "VALUES (3, 1, 2026, 9, 'done', '/renders/2026-09-mia.mp4', 1)",
    );
    raw.execute(
      'INSERT INTO month_items (month_id, key, create_time_utc, capture_day, kind, filename, '
      'width, height, duration_ms, scores_json, video_path, still_path) VALUES '
      "(3, 'sh:1|$WHATSAPP_PHOTO', '2026-09-05T05:50:09.000Z', '2026-09-05', 'photo', "
      "'$WHATSAPP_PHOTO', 1080, 1920, 0, '[]', NULL, '/media/done/still.jpg')",
    );

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    final doneItems = await (db.select(db.monthItems)..where((t) => t.monthId.equals(3))).get();
    final flagged = await (db.select(db.monthItems)..where((t) => t.dateUncertain)).get();
    await db.close();
    schema.close();

    expect(doneItems.single.dateUncertain, isFalse);
    expect(flagged.map((row) => row.monthId), isNot(contains(3)));
    expect(flagged.map((row) => row.filename), <String>[WHATSAPP_PHOTO, WHATSAPP_VIDEO]);
  });

  test('migratedDatabaseReadsTheFlagThroughTheApp', () async {
    final schema = await verifier.schemaAt(1);
    fillVersionOne(schema);

    final db = AppDatabase(schema.newConnection());
    final rows = await db.select(db.monthItems).get();
    await db.close();
    schema.close();

    expect(
      <String, bool>{for (final row in rows) row.filename: row.dateUncertain},
      <String, bool>{
        for (final name in OTHER_NAMES) name: false,
        WHATSAPP_PHOTO: true,
        WHATSAPP_VIDEO: true,
      },
    );
  });

  // The app was killed after the column was added but before drift stored version 2.
  test('migrationCutOffAfterAddingTheColumnRunsAgain', () async {
    final schema = await verifier.schemaAt(1);
    fillVersionOne(schema);
    schema.rawDatabase.execute(
      'ALTER TABLE month_items ADD COLUMN date_uncertain INTEGER NOT NULL DEFAULT 0 '
      'CHECK (date_uncertain IN (0, 1))',
    );

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    final flagged = await (db.select(db.monthItems)..where((t) => t.dateUncertain)).get();
    await db.close();
    schema.close();

    expect(flagged.map((row) => row.filename), <String>[WHATSAPP_PHOTO, WHATSAPP_VIDEO]);
  });

  test('v2ToV3KeepsEveryRowAndAddsEmptyExportColumns', () async {
    final schema = await verifier.schemaAt(2);
    fillVersionOne(schema);
    final before = snapshot(schema);

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    await db.close();
    final after = snapshot(schema);
    schema.close();

    for (final table in ALL_TABLES.where((table) => table != 'months')) {
      expect(after[table], before[table], reason: table);
    }
    final months = after['months']!;
    expect(months, hasLength(before['months']!.length));
    for (var index = 0; index < months.length; index++) {
      final row = Map<String, Object?>.of(months[index]);
      expect(row.remove('last_export_at'), isNull);
      expect(row.remove('last_export_kind'), isNull);
      expect(row, before['months']![index]);
    }
  });

  // The app was killed after one column was added but before drift stored version 3.
  test('migrationCutOffAfterAddingOneColumnRunsAgain', () async {
    final schema = await verifier.schemaAt(2);
    fillVersionOne(schema);
    schema.rawDatabase.execute('ALTER TABLE months ADD COLUMN last_export_at TEXT NULL');
    final before = snapshot(schema);

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    await db.close();
    final after = snapshot(schema);
    schema.close();

    expect(after['months']!.map((row) => row['last_export_kind']), everyElement(isNull));
    expect(after['months']!.map((row) => row['id']), <Object?>[1, 2]);
    for (final table in ALL_TABLES.where((table) => table != 'months')) {
      expect(after[table], before[table], reason: table);
    }
  });

  test('v3ToV4KeepsEveryRowAndMarksNoDayViewed', () async {
    final schema = await verifier.schemaAt(3);
    fillVersionOne(schema);
    final before = snapshot(schema);

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    final slots = await db.select(db.slots).get();
    await db.close();
    expect(snapshot(schema), before);
    schema.close();

    expect(slots, hasLength(2));
    expect(slots.map((row) => row.isViewed), everyElement(isFalse));
  });

  // The app was killed after the column was added but before drift stored version 4.
  test('migrationCutOffAfterAddingTheViewedColumnRunsAgain', () async {
    final schema = await verifier.schemaAt(3);
    fillVersionOne(schema);
    schema.rawDatabase.execute(
      'ALTER TABLE slots ADD COLUMN is_viewed INTEGER NOT NULL DEFAULT 0 '
      'CHECK (is_viewed IN (0, 1))',
    );
    final before = snapshot(schema);

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    await db.close();
    expect(snapshot(schema), before);
    schema.close();
  });

  test('freshDatabaseMatchesTheLatestSchema', () async {
    final db = AppDatabase(NativeDatabase.memory());

    await db.validateDatabaseSchema();
    await db.close();
  });
}
