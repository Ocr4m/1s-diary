import 'dart:typed_data';

import 'package:app/import/media_analyzer.dart';
import 'package:app/import/method_channel_media_analyzer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel ANALYSIS_CHANNEL = MethodChannel(ANALYSIS_METHOD_CHANNEL);
const String CLIP = '/media/clip.mp4';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];

  /// Answers every call with [reply] and records it.
  void answer(Object? reply) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      ANALYSIS_CHANNEL,
      (call) async {
        calls.add(call);
        return reply;
      },
    );
  }

  tearDown(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      ANALYSIS_CHANNEL,
      null,
    );
  });

  test('analyzeVideoParsesScores', () async {
    answer(<String, Object?>{
      'durationMs': 2000,
      'displayWidth': 1920,
      'displayHeight': 1080,
      'scores': Float64List.fromList(<double>[0.25, 1.0]),
    });

    final analysis = await const MethodChannelMediaAnalyzer().analyzeVideo(CLIP);

    expect(calls.single.method, 'analyzeVideo');
    expect(calls.single.arguments, <String, Object?>{'path': CLIP});
    expect(analysis.durationMs, 2000);
    expect(analysis.displayWidth, 1920);
    expect(analysis.displayHeight, 1080);
    expect(analysis.scores, <double>[0.25, 1.0]);
  });

  test('probeImageParsesDisplaySize', () async {
    answer(<String, Object?>{'displayWidth': 3000, 'displayHeight': 4000});

    final size = await const MethodChannelMediaAnalyzer().probeImage('/media/still.jpg');

    expect(calls.single.method, 'probeImage');
    expect(size, const ImageSize(displayWidth: 3000, displayHeight: 4000));
  });

  test('probeParsesStreamFacts', () async {
    answer(<String, Object?>{'durationMs': 3017, 'width': 1080, 'height': 1920, 'hasAudio': true});

    final probe = await const MethodChannelMediaAnalyzer().probe(CLIP);

    expect(calls.single.method, 'probe');
    expect(probe, const ProbeResult(durationMs: 3017, width: 1080, height: 1920, hasAudio: true));
  });

  test('filmstripSendsArgumentsAndReturnsPaths', () async {
    answer(<Object?>['/strip/frame_00.jpg', '/strip/frame_01.jpg']);

    final paths = await const MethodChannelMediaAnalyzer().filmstrip(
      CLIP,
      count: 2,
      heightPx: 96,
      outDir: '/strip',
    );

    expect(calls.single.method, 'filmstrip');
    expect(calls.single.arguments, <String, Object?>{
      'path': CLIP,
      'count': 2,
      'heightPx': 96,
      'outDir': '/strip',
    });
    expect(paths, <String>['/strip/frame_00.jpg', '/strip/frame_01.jpg']);
  });

  test('freeBytesReturnsNativeValue', () async {
    answer(5000000000);

    final freeBytes = await const MethodChannelMediaAnalyzer().freeBytes();

    expect(calls.single.method, 'freeBytes');
    expect(freeBytes, 5000000000);
  });

  test('writeFramePassesArguments', () async {
    answer(true);

    await const MethodChannelMediaAnalyzer().writeFrame(
      CLIP,
      '/media/still.jpg',
      atMs: 1500,
      heightPx: 720,
    );

    expect(calls.single.method, 'writeFrame');
    expect(calls.single.arguments, <String, Object?>{
      'path': CLIP,
      'destPath': '/media/still.jpg',
      'atMs': 1500,
      'heightPx': 720,
    });
  });

  test('embeddedCaptureTimeConvertsEpochMs', () async {
    answer(1792475409000);

    final time = await const MethodChannelMediaAnalyzer().embeddedCaptureTime(CLIP);

    expect(calls.single.method, 'embeddedCaptureTime');
    expect(calls.single.arguments, <String, Object?>{'path': CLIP});
    expect(time, DateTime.utc(2026, 10, 20, 5, 50, 9));
    expect(time!.isUtc, isTrue);
  });

  test('embeddedCaptureTimeIsNullWhenNativeKnowsNone', () async {
    answer(null);

    final time = await const MethodChannelMediaAnalyzer().embeddedCaptureTime(CLIP);

    expect(time, isNull);
  });

  test('platformErrorBecomesMediaAnalysisException', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      ANALYSIS_CHANNEL,
      (call) async => throw PlatformException(code: 'ANALYSIS_FAILED', message: 'no video track'),
    );

    final probing = const MethodChannelMediaAnalyzer().probe(CLIP);

    await expectLater(
      probing,
      throwsA(
        isA<MediaAnalysisException>().having((error) => error.message, 'message', 'no video track'),
      ),
    );
  });

  test('missingReplyBecomesMediaAnalysisException', () async {
    answer(null);

    final analyzing = const MethodChannelMediaAnalyzer().analyzeVideo(CLIP);

    await expectLater(analyzing, throwsA(isA<MediaAnalysisException>()));
  });

  test('malformedReplyBecomesMediaAnalysisException', () async {
    answer(<String, Object?>{'displayWidth': 'wide', 'displayHeight': 4000});

    final probing = const MethodChannelMediaAnalyzer().probeImage('/media/still.jpg');

    await expectLater(probing, throwsA(isA<MediaAnalysisException>()));
  });

  test('malformedFreeBytesBecomesMediaAnalysisException', () async {
    answer('lots');

    final reading = const MethodChannelMediaAnalyzer().freeBytes();

    await expectLater(reading, throwsA(isA<MediaAnalysisException>()));
  });

  test('wrongReplyShapeBecomesMediaAnalysisException', () async {
    answer(<Object?>['not', 'a', 'map']);

    final probing = const MethodChannelMediaAnalyzer().probe(CLIP);

    await expectLater(probing, throwsA(isA<MediaAnalysisException>()));
  });

  test('missingPluginBecomesMediaAnalysisException', () async {
    // No mock handler is registered, so the call fails with MissingPluginException.
    final probing = const MethodChannelMediaAnalyzer().probe(CLIP);

    await expectLater(probing, throwsA(isA<MediaAnalysisException>()));
  });
}
