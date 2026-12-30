import 'dart:async';
import 'dart:io';

import 'package:app/import/filmstrip_cache.dart';
import 'package:app/import/media_analyzer.dart';
import 'package:app/import/media_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const String KEY = 'id:clip';
const String VIDEO_PATH = '/media/clip.mp4';

/// Writes frames like the native analyzer: `frame_NN.jpg` in the requested folder.
class FakeFrameAnalyzer implements MediaAnalyzer {
  int calls = 0;
  MediaAnalysisException? failure;

  /// When set, a strip is written only once this completes.
  Completer<void>? gate;
  final List<(String, int, int)> requests = <(String, int, int)>[];

  @override
  Future<List<String>> filmstrip(
    String path, {
    required int count,
    required int heightPx,
    required String outDir,
  }) async {
    calls++;
    requests.add((path, count, heightPx));
    await gate?.future;
    final error = failure;
    if (error != null) {
      throw error;
    }
    await Directory(outDir).create(recursive: true);
    return <String>[
      for (var index = 0; index < count; index++)
        (File(
          p.join(outDir, 'frame_${index.toString().padLeft(2, '0')}.jpg'),
        )..writeAsStringSync('jpeg')).path,
    ];
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory root;
  late MediaStore store;
  late FakeFrameAnalyzer analyzer;
  late FilmstripCache cache;

  setUp(() {
    root = Directory.systemTemp.createTempSync('filmstrip_cache_test');
    store = MediaStore(root);
    analyzer = FakeFrameAnalyzer();
    cache = FilmstripCache(analyzer, store);
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  test('firstRequestWritesFramesIntoTheItemsMediaFolder', () async {
    final frames = await cache.framesFor(KEY, VIDEO_PATH);

    expect(frames, hasLength(FILMSTRIP_FRAME_COUNT));
    expect(analyzer.requests.single, (VIDEO_PATH, FILMSTRIP_FRAME_COUNT, FILMSTRIP_HEIGHT_PX));
    for (final frame in frames) {
      expect(p.isWithin(store.filmstripDirFor(KEY), frame), isTrue);
    }
    expect(p.dirname(store.filmstripDirFor(KEY)), p.dirname(store.videoPathFor(KEY)));
  });

  test('secondRequestReadsTheCacheWithoutTheAnalyzer', () async {
    final first = await cache.framesFor(KEY, VIDEO_PATH);

    final second = await FilmstripCache(analyzer, store).framesFor(KEY, VIDEO_PATH);

    expect(second, first);
    expect(analyzer.calls, 1);
  });

  test('aMissingFrameRegeneratesTheStrip', () async {
    final first = await cache.framesFor(KEY, VIDEO_PATH);
    File(first.last).deleteSync();

    final second = await cache.framesFor(KEY, VIDEO_PATH);

    expect(analyzer.calls, 2);
    expect(File(second.last).existsSync(), isTrue);
  });

  test('aFailedStripIsNotCached', () async {
    analyzer.failure = const MediaAnalysisException('decoder failed');
    await expectLater(cache.framesFor(KEY, VIDEO_PATH), throwsA(isA<MediaAnalysisException>()));

    analyzer.failure = null;
    final frames = await cache.framesFor(KEY, VIDEO_PATH);

    expect(frames, hasLength(FILMSTRIP_FRAME_COUNT));
    expect(analyzer.calls, 2);
  });

  test('anIndexForOtherFrameSettingsRegeneratesTheStrip', () async {
    await cache.framesFor(KEY, VIDEO_PATH);
    final index = File(p.join(store.filmstripDirFor(KEY), FILMSTRIP_INDEX_FILENAME));
    final lines = index.readAsLinesSync();
    expect(lines.first, 'frames=$FILMSTRIP_FRAME_COUNT height=$FILMSTRIP_HEIGHT_PX');
    index.writeAsStringSync(
      <String>['frames=$FILMSTRIP_FRAME_COUNT height=120', ...lines.skip(1)].join('\n'),
    );

    await cache.framesFor(KEY, VIDEO_PATH);

    expect(analyzer.calls, 2);
    expect(index.readAsLinesSync().first, lines.first);
  });

  test('anIndexWithoutFrameSettingsRegeneratesTheStrip', () async {
    final frames = await cache.framesFor(KEY, VIDEO_PATH);
    File(p.join(store.filmstripDirFor(KEY), FILMSTRIP_INDEX_FILENAME))
        .writeAsStringSync(frames.map(p.basename).join('\n'));

    await cache.framesFor(KEY, VIDEO_PATH);

    expect(analyzer.calls, 2);
  });

  test('concurrentRequestsShareOneStrip', () async {
    final gate = analyzer.gate = Completer<void>();
    final first = cache.framesFor(KEY, VIDEO_PATH);
    final second = cache.framesFor(KEY, VIDEO_PATH);
    // Let both requests get past their index checks before the strip is written.
    await pumpEventQueue();
    gate.complete();

    expect(await second, await first);
    expect(analyzer.calls, 1);
  });
}
