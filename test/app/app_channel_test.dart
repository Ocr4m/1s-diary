import 'package:app/app/app_channel.dart';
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
}
