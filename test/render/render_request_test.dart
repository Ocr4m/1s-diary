import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_builder.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/render/render_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../domain/fixtures.dart';

const String OUTPUT_PATH = '/out/month.mp4';

/// Berlin in 2026: CEST (+02:00) from 29 Mar 01:00 UTC until 25 Oct 01:00 UTC, else CET (+01:00).
Duration berlinOffsetAt(DateTime utc) {
  final summerStart = DateTime.utc(2026, 3, 29, 1);
  final summerEnd = DateTime.utc(2026, 10, 25, 1);
  final isSummer = !utc.isBefore(summerStart) && utc.isBefore(summerEnd);
  return Duration(hours: isSummer ? 2 : 1);
}

RenderRequest requestFor(MonthPlan plan, {OffsetAt offsetAt = plusOneHour}) {
  return buildRenderRequest(plan, locale: 'de', outputPath: OUTPUT_PATH, offsetAt: offsetAt);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  test('skipsEmptyDaysAndLabelsFilledDay', () {
    final plan = build(<MediaItem>[
      item('video', at(1), MediaKind.video),
      item('photo', at(1, 11), MediaKind.photo),
    ]).assign(d(3), 'photo');

    final segments = requestFor(plan).segments;

    expect(segments, hasLength(2));
    expect(segments[0].isImage, isFalse);
    expect(segments[1].label, 'Sa., 3. Okt. 2026');
    expect(segments[1].isImage, isTrue);
    expect(segments[1].path, '/media/photo.jpg');
    expect(segments[1].durationMs, 1000);
  });

  test('segmentDurationClamped', () {
    final plan = build(<MediaItem>[item('short', at(1), MediaKind.video, durationMs: 600)]);

    final segment = requestFor(plan).segments.single;

    expect(segment.durationMs, 600);
    expect(segment.startMs, 0);
    expect(segment.path, '/media/short.mp4');
  });

  test('aClipWithoutLengthShowsItsStillSoTheMonthCanBeMade', () {
    final plan = build(<MediaItem>[item('empty', at(1), MediaKind.video, durationMs: 0)]);

    final segment = requestFor(plan).segments.single;

    expect(segment.isImage, isTrue);
    expect(segment.path, '/media/empty.jpg');
    expect(segment.startMs, 0);
    expect(segment.durationMs, 1000);
  });

  test('landscapeCropApplied', () {
    final plan = build(<MediaItem>[
      item('wide', at(1), MediaKind.video, width: 1920, height: 1080),
    ]);

    final segment = requestFor(plan).segments.single;

    expect(segment.crop.left, closeTo(0.3418, 0.0001));
  });

  test('movingItemWithoutVideoPathThrowsNamingKey', () {
    final broken = MediaItem(
      key: 'broken',
      createTimeUtc: at(1),
      kind: MediaKind.video,
      filename: 'broken.mp4',
      width: 1080,
      height: 1920,
      durationMs: 3000,
      scores: const <double>[],
      videoPath: null,
      stillPath: '/media/broken.jpg',
    );

    expect(
      () => requestFor(build(<MediaItem>[broken])),
      throwsA(isA<RenderPlanException>().having((e) => e.message, 'message', contains('broken'))),
    );
  });

  test('creationTimeIsLastDayAt2359WinterTimeAfterDstEnds', () {
    final plan = buildMonth(year: 2026, month: 10, items: <MediaItem>[], offsetAt: berlinOffsetAt);

    final request = requestFor(plan, offsetAt: berlinOffsetAt);

    expect(
      DateTime.fromMillisecondsSinceEpoch(request.creationTimeEpochMs, isUtc: true),
      DateTime.utc(2026, 10, 31, 22, 59),
    );
  });

  test('creationTimeIsLastDayAt2359SummerTime', () {
    final plan = buildMonth(year: 2026, month: 9, items: <MediaItem>[], offsetAt: berlinOffsetAt);

    final request = requestFor(plan, offsetAt: berlinOffsetAt);

    expect(
      DateTime.fromMillisecondsSinceEpoch(request.creationTimeEpochMs, isUtc: true),
      DateTime.utc(2026, 9, 30, 21, 59),
    );
  });

  test('toMapRoundTrip', () {
    final plan = build(<MediaItem>[
      item('wide', at(1), MediaKind.video, width: 1920, height: 1080),
    ]);

    final map = requestFor(plan).toMap();

    expect(
      map.keys,
      containsAll(<String>[
        'segments',
        'outputPath',
        'width',
        'height',
        'fps',
        'creationTimeEpochMs',
      ]),
    );
    expect(map['outputPath'], OUTPUT_PATH);
    // Last day of October 2026 at 23:59 under the fixed +01:00 offset.
    expect(map['creationTimeEpochMs'], DateTime.utc(2026, 10, 31, 22, 59).millisecondsSinceEpoch);
    expect(map['width'], 1080);
    expect(map['height'], 1920);
    expect(map['fps'], 30);
    final segmentMap = (map['segments']! as List<Object>).single as Map<String, Object>;
    expect(segmentMap['isImage'], false);
    expect(segmentMap['path'], '/media/wide.mp4');
    final crop = segmentMap['crop']! as Map<String, Object>;
    expect(crop.keys, containsAll(<String>['left', 'top', 'width', 'height']));
    expect(crop['left'], isA<double>());
  });
}
