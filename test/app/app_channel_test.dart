import 'package:app/app/app_channel.dart';
import 'package:app/app/background_work.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(APP_CHANNEL);
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('eachScreenHoldsTheScreenOnUnderItsOwnName', () async {
    final calls = <Map<Object?, Object?>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'setKeepScreenOn');
      calls.add(call.arguments as Map<Object?, Object?>);
      return null;
    });
    const appChannel = MethodChannelAppChannel();

    await appChannel.setKeepScreenOn(true, owner: SCREEN_OWNER_RENDER_PREVIEW);
    await appChannel.setKeepScreenOn(true, owner: SCREEN_OWNER_SHARE_RECEIVE);
    await appChannel.setKeepScreenOn(false, owner: SCREEN_OWNER_RENDER_PREVIEW);

    expect(calls, <Map<Object?, Object?>>[
      <String, Object?>{'on': true, 'owner': SCREEN_OWNER_RENDER_PREVIEW},
      <String, Object?>{'on': true, 'owner': SCREEN_OWNER_SHARE_RECEIVE},
      <String, Object?>{'on': false, 'owner': SCREEN_OWNER_RENDER_PREVIEW},
    ]);
    expect(SCREEN_OWNER_RENDER_PREVIEW, isNot(SCREEN_OWNER_SHARE_RECEIVE));
  });

  test('backgroundWorkSendsItsKindNoticeProgressAndOutcome', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    const appChannel = MethodChannelAppChannel();
    const notice = WorkNotice(
      progressChannelName: 'In progress',
      resultChannelName: 'Finished',
      title: 'Mia · October 2026',
      progressText: 'Rendering the video…',
      doneTitle: 'October 2026 is ready',
      doneText: 'Tap to watch it.',
      failedText: 'The video could not be made.',
    );

    await appChannel.startBackgroundWork(WorkKind.render, notice);
    await appChannel.reportBackgroundProgress(0.5);
    await appChannel.finishBackgroundWork(succeeded: true);

    expect(calls.map((call) => call.method), <String>[
      'startBackgroundWork',
      'reportBackgroundProgress',
      'finishBackgroundWork',
    ]);
    expect(calls[0].arguments, <String, Object?>{
      'kind': 'render',
      'notice': <String, Object?>{
        'progressChannelName': 'In progress',
        'resultChannelName': 'Finished',
        'title': 'Mia · October 2026',
        'progressText': 'Rendering the video…',
        'doneTitle': 'October 2026 is ready',
        'doneText': 'Tap to watch it.',
        'failedText': 'The video could not be made.',
      },
    });
    expect(calls[1].arguments, <String, Object?>{'progress': 0.5});
    expect(calls[2].arguments, <String, Object?>{'succeeded': true});
  });

  test('backgroundWorkNeverFailsTheWorkItKeepsGoing', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'BROKEN');
    });
    const appChannel = MethodChannelAppChannel();

    await appChannel.reportBackgroundProgress(0.5);
    await appChannel.finishBackgroundWork(succeeded: false);
  });
}
