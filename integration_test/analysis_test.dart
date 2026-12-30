// On-device checks of the native media analyzer against synthetic media.
//
// Run with the phone plugged in (`flutter devices` lists its id):
//   flutter test integration_test/analysis_test.dart -d <device-id>
// or all integration tests with `flutter test integration_test -d <device-id>`. The media comes
// from integration_test/test_media.g.dart; regenerate it with tool/make_test_assets.sh.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:app/domain/second_picker.dart';
import 'package:app/import/media_analyzer.dart';
import 'package:app/import/method_channel_media_analyzer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import 'asset_files.dart';

const int FILMSTRIP_FRAMES = 12;
const int FILMSTRIP_HEIGHT_PX = 96;
const int STILL_FRAME_HEIGHT_PX = 240;
const int ASSET_DURATION_MS = 2000;
const int DURATION_TOLERANCE_MS = 100;
const int STILL_WIDTH = 4000;
const int STILL_HEIGHT = 3000;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const MediaAnalyzer analyzer = MethodChannelMediaAnalyzer();
  late Directory workDir;

  setUp(() async {
    workDir = await (await getTemporaryDirectory()).createTemp('analysis_test');
  });

  tearDown(() async {
    await workDir.delete(recursive: true);
  });

  testWidgets('landscapeClipGivesQuarterSecondScores', (tester) async {
    final path = await copyAsset('landscape.mp4', workDir);

    final analysis = await analyzer.analyzeVideo(path);

    debugPrint('landscape.mp4 scores: ${analysis.scores}');
    expect(analysis.displayWidth, greaterThan(analysis.displayHeight));
    expect(analysis.durationMs, closeTo(ASSET_DURATION_MS, DURATION_TOLERANCE_MS));
    expect(analysis.scores.length, closeTo(analysis.durationMs / SCORE_SAMPLE_MS, 1));
    expect(analysis.scores, everyElement(inInclusiveRange(0.0, 1.0)));
    // The clip carries a steady tone, so its loudness curve is not flat zero.
    expect(analysis.scores.reduce((a, b) => a > b ? a : b), greaterThan(0.0));
  });

  testWidgets('portraitClipReportsPortraitDisplaySize', (tester) async {
    final path = await copyAsset('portrait.mp4', workDir);

    final probe = await analyzer.probe(path);

    expect(probe.width, lessThan(probe.height));
    expect(probe.hasAudio, isTrue);
  });

  testWidgets('filmstripWritesRequestedFrames', (tester) async {
    final path = await copyAsset('landscape.mp4', workDir);
    final outDir = '${workDir.path}/filmstrip';

    final frames = await analyzer.filmstrip(
      path,
      count: FILMSTRIP_FRAMES,
      heightPx: FILMSTRIP_HEIGHT_PX,
      outDir: outDir,
    );

    expect(frames, hasLength(FILMSTRIP_FRAMES));
    expect(frames.toSet(), hasLength(FILMSTRIP_FRAMES));
    for (final frame in frames) {
      expect(File(frame).existsSync(), isTrue, reason: frame);
    }
    final firstFrame = await _decode(frames.first);
    expect(firstFrame.height, FILMSTRIP_HEIGHT_PX);
    expect(firstFrame.width, greaterThan(firstFrame.height));
  });

  testWidgets('rotatedClipReportsDisplaySize', (tester) async {
    // Stored 1920x1080 with a 90 degree display matrix, like portrait phone video.
    final path = await copyAsset('rotated.mp4', workDir);

    final probe = await analyzer.probe(path);
    final analysis = await analyzer.analyzeVideo(path);

    expect(probe.height, greaterThan(probe.width));
    expect(analysis.displayHeight, greaterThan(analysis.displayWidth));
    expect(analysis.scores.length, closeTo(analysis.durationMs / SCORE_SAMPLE_MS, 1));
  });

  testWidgets('rotatedClipFilmstripIsPortrait', (tester) async {
    final path = await copyAsset('rotated.mp4', workDir);

    final frames = await analyzer.filmstrip(
      path,
      count: FILMSTRIP_FRAMES,
      heightPx: FILMSTRIP_HEIGHT_PX,
      outDir: '${workDir.path}/rotated_strip',
    );

    final firstFrame = await _decode(frames.first);
    expect(firstFrame.height, FILMSTRIP_HEIGHT_PX);
    expect(firstFrame.width, lessThan(firstFrame.height));
  });

  testWidgets('writeFrameWritesAJpegOfTheHeight', (tester) async {
    final path = await copyAsset('landscape.mp4', workDir);
    final destPath = '${workDir.path}/still_frame.jpg';

    // Past the 2 s clip's end, so the clamp is exercised too.
    await analyzer.writeFrame(
      path,
      destPath,
      atMs: ASSET_DURATION_MS * 2,
      heightPx: STILL_FRAME_HEIGHT_PX,
    );

    final bytes = await File(destPath).readAsBytes();
    expect(bytes.sublist(0, 2), <int>[0xFF, 0xD8]);
    final frame = await _decode(destPath);
    expect(frame.height, STILL_FRAME_HEIGHT_PX);
    expect(frame.width, greaterThan(frame.height));
  });

  testWidgets('shorterFilmstripRemovesStaleFrames', (tester) async {
    final path = await copyAsset('landscape.mp4', workDir);
    final outDir = '${workDir.path}/reused_strip';
    await analyzer.filmstrip(path, count: 4, heightPx: FILMSTRIP_HEIGHT_PX, outDir: outDir);

    final frames = await analyzer.filmstrip(
      path,
      count: 2,
      heightPx: FILMSTRIP_HEIGHT_PX,
      outDir: outDir,
    );

    final onDisk = Directory(outDir).listSync().map((entry) => entry.path).toSet();
    expect(onDisk, frames.toSet());
  });

  testWidgets('stillGivesItsDisplaySize', (tester) async {
    final path = await copyAsset('still.jpg', workDir);

    final size = await analyzer.probeImage(path);

    expect(size, const ImageSize(displayWidth: STILL_WIDTH, displayHeight: STILL_HEIGHT));
  });

  testWidgets('missingFileFailsWithTypedException', (tester) async {
    final analyzing = analyzer.analyzeVideo('${workDir.path}/missing.mp4');

    await expectLater(analyzing, throwsA(isA<MediaAnalysisException>()));
  });

  testWidgets('generatedClipCarriesNoCaptureTime', (tester) async {
    // tool/make_test_assets.sh writes no creation_time, so the container date is absent.
    final path = await copyAsset('landscape.mp4', workDir);

    expect(await analyzer.embeddedCaptureTime(path), isNull);
  });

  testWidgets('freeBytesIsPositive', (tester) async {
    expect(await analyzer.freeBytes(), greaterThan(0));
  });
}

Future<ui.Image> _decode(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final frame = await codec.getNextFrame();
  return frame.image;
}
