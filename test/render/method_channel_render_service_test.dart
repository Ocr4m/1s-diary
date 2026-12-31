import 'package:app/domain/portrait_crop.dart';
import 'package:app/render/method_channel_render_service.dart';
import 'package:app/render/render_request.dart';
import 'package:app/render/render_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel RENDER_CHANNEL = MethodChannel(RENDER_METHOD_CHANNEL);
const EventChannel PROGRESS_CHANNEL = EventChannel(RENDER_PROGRESS_CHANNEL);

const RenderRequest REQUEST = RenderRequest(
  segments: <RenderSegment>[
    RenderSegment(
      path: '/media/clip.mp4',
      isImage: false,
      startMs: 1500,
      durationMs: 1000,
      crop: NormalizedRect(0, 0, 1, 1),
      label: 'Sat, Oct 3, 2026',
    ),
  ],
  outputPath: '/out/month.mp4',
  creationTimeEpochMs: 1793487540000,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TestDefaultBinaryMessenger messenger() {
    return TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  }

  tearDown(() {
    messenger().setMockMethodCallHandler(RENDER_CHANNEL, null);
    messenger().setMockStreamHandler(PROGRESS_CHANNEL, null);
  });

  test('sendsRequestMapToRenderMethod', () async {
    final calls = <MethodCall>[];
    messenger().setMockMethodCallHandler(RENDER_CHANNEL, (call) async {
      calls.add(call);
      return null;
    });

    await const MethodChannelRenderService().render(REQUEST);

    expect(calls, hasLength(1));
    expect(calls.single.method, 'render');
    expect(calls.single.arguments, REQUEST.toMap());
  });

  test('sendsTheNotificationTextsWithTheRequest', () async {
    const notice = RenderNotice(
      progressChannelName: 'Making videos',
      resultChannelName: 'Finished videos',
      title: 'Mia · October 2026',
      progressText: 'Rendering the video…',
      doneTitle: 'October 2026 is ready',
      doneText: 'Tap to watch it.',
      failedText: 'The video could not be made.',
    );
    final calls = <MethodCall>[];
    messenger().setMockMethodCallHandler(RENDER_CHANNEL, (call) async {
      calls.add(call);
      return null;
    });

    await const MethodChannelRenderService().render(REQUEST, notice: notice);

    expect(calls.single.arguments, <String, Object?>{
      ...REQUEST.toMap(),
      'notice': <String, Object?>{
        'progressChannelName': 'Making videos',
        'resultChannelName': 'Finished videos',
        'title': 'Mia · October 2026',
        'progressText': 'Rendering the video…',
        'doneTitle': 'October 2026 is ready',
        'doneText': 'Tap to watch it.',
        'failedText': 'The video could not be made.',
      },
    });
  });

  test('platformErrorBecomesRenderFailed', () async {
    messenger().setMockMethodCallHandler(RENDER_CHANNEL, (call) async {
      throw PlatformException(code: 'RENDER_FAILED', message: 'encoder exploded');
    });

    final rendering = const MethodChannelRenderService().render(REQUEST);

    await expectLater(
      rendering,
      throwsA(
        isA<RenderFailedException>().having(
          (error) => error.message,
          'message',
          'encoder exploded',
        ),
      ),
    );
  });

  test('platformErrorWithoutMessageUsesCode', () async {
    messenger().setMockMethodCallHandler(RENDER_CHANNEL, (call) async {
      throw PlatformException(code: 'BUSY');
    });

    final rendering = const MethodChannelRenderService().render(REQUEST);

    await expectLater(
      rendering,
      throwsA(isA<RenderFailedException>().having((error) => error.message, 'message', 'BUSY')),
    );
  });

  test('forwardsProgressEvents', () async {
    messenger().setMockStreamHandler(
      PROGRESS_CHANNEL,
      MockStreamHandler.inline(
        onListen: (arguments, events) {
          events.success(0.25);
          events.success(1.0);
        },
      ),
    );
    messenger().setMockMethodCallHandler(RENDER_CHANNEL, (call) async {
      // Let the progress events reach Dart before the render call completes.
      await Future<void>.delayed(Duration.zero);
      return null;
    });
    final progress = <double>[];

    await const MethodChannelRenderService().render(REQUEST, onProgress: progress.add);

    expect(progress, <double>[0.25, 1.0]);
  });
}
