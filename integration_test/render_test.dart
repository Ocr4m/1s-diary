// On-device check that the native renderer stitches synthetic media into one portrait MP4.
//
// Run with the phone plugged in (`flutter devices` lists its id):
//   flutter test integration_test/render_test.dart -d <device-id>
// or all integration tests with `flutter test integration_test -d <device-id>`. The media comes
// from integration_test/test_media.g.dart; regenerate it with tool/make_test_assets.sh.

import 'dart:io';

import 'package:app/domain/date_label.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/portrait_crop.dart';
import 'package:app/import/method_channel_media_analyzer.dart';
import 'package:app/render/method_channel_render_service.dart';
import 'package:app/render/render_request.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';

import 'asset_files.dart';

const String LOCALE = 'de';
const int SEGMENT_MS = 1000;
const int PORTRAIT_WIDTH = 1080;
const int PORTRAIT_HEIGHT = 1920;
const int LANDSCAPE_WIDTH = 1920;
const int LANDSCAPE_HEIGHT = 1080;
const int STILL_WIDTH = 4000;
const int STILL_HEIGHT = 3000;
const double CENTRE_CROP_X = 0.5;
const String OUTPUT_NAME = 'render_test_month.mp4';
const int EXPECTED_DURATION_MS = 3000;
const int DURATION_TOLERANCE_MS = 100;

/// 31 Oct 2026 23:59 in Berlin (CET); MP4 keeps whole seconds only.
const int CREATION_TIME_EPOCH_MS = 1793487540000;

RenderSegment segment({
  required String path,
  required bool isImage,
  required int width,
  required int height,
  required int day,
}) {
  return RenderSegment(
    path: path,
    isImage: isImage,
    startMs: 0,
    durationMs: SEGMENT_MS,
    crop: portraitCrop(width: width, height: height, cropX: CENTRE_CROP_X),
    label: dateLabel(LocalDate(2026, 10, day), LOCALE),
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting();
  });

  testWidgets('rendersPortraitLandscapeAndStillIntoOneFile', (tester) async {
    final workDir = await (await getTemporaryDirectory()).createTemp('render_test');
    addTearDown(() => workDir.delete(recursive: true));
    // Kept after the run in app-specific external storage so it can be pulled with adb.
    final outputDir = await getExternalStorageDirectory() ?? workDir;
    final outputPath = '${outputDir.path}/$OUTPUT_NAME';
    // A file left by an earlier run must not satisfy the assertions below.
    final staleOutput = File(outputPath);
    if (staleOutput.existsSync()) {
      staleOutput.deleteSync();
    }
    final request = RenderRequest(
      segments: <RenderSegment>[
        segment(
          path: await copyAsset('portrait.mp4', workDir),
          isImage: false,
          width: PORTRAIT_WIDTH,
          height: PORTRAIT_HEIGHT,
          day: 1,
        ),
        segment(
          path: await copyAsset('landscape.mp4', workDir),
          isImage: false,
          width: LANDSCAPE_WIDTH,
          height: LANDSCAPE_HEIGHT,
          day: 2,
        ),
        segment(
          path: await copyAsset('still.jpg', workDir),
          isImage: true,
          width: STILL_WIDTH,
          height: STILL_HEIGHT,
          day: 3,
        ),
      ],
      outputPath: outputPath,
      creationTimeEpochMs: CREATION_TIME_EPOCH_MS,
    );
    final progress = <double>[];

    await const MethodChannelRenderService().render(request, onProgress: progress.add);

    final output = File(outputPath);
    debugPrint('Rendered test month to $outputPath');
    expect(output.existsSync(), isTrue);
    expect(output.lengthSync(), greaterThan(0));
    expect(progress, everyElement(inInclusiveRange(0.0, 1.0)));
    final probe = await const MethodChannelMediaAnalyzer().probe(outputPath);
    debugPrint('Rendered month probes as $probe');
    expect(probe.width, PORTRAIT_WIDTH);
    expect(probe.height, PORTRAIT_HEIGHT);
    expect(probe.durationMs, closeTo(EXPECTED_DURATION_MS, DURATION_TOLERANCE_MS));
    expect(probe.hasAudio, isTrue);
    // Read back through MediaMetadataRetriever's METADATA_KEY_DATE, as galleries do.
    final creationTime = await const MethodChannelMediaAnalyzer().embeddedCaptureTime(outputPath);
    expect(creationTime, DateTime.fromMillisecondsSinceEpoch(CREATION_TIME_EPOCH_MS, isUtc: true));
  });
}
