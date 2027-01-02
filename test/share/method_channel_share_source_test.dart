import 'package:app/share/share_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(SHARE_METHOD_CHANNEL);
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('takePendingParsesUris', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'takePending');
      return <Object?>['content://photos/1', 'content://photos/2'];
    });

    final uris = await MethodChannelShareSource().takePending();

    expect(uris, <Uri>[Uri.parse('content://photos/1'), Uri.parse('content://photos/2')]);
  });

  test('describeMapsMissingDateToNull', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'describe');
      expect(call.arguments, <String, Object?>{'uri': 'content://photos/1'});
      return <Object?, Object?>{
        'displayName': 'IMG_1.jpg',
        'mimeType': 'image/jpeg',
        'dateTakenMs': null,
        'sizeBytes': 1234,
        'authority': 'com.whatsapp.provider.media',
      };
    });

    final info = await MethodChannelShareSource().describe(Uri.parse('content://photos/1'));

    expect(info.displayName, 'IMG_1.jpg');
    expect(info.mimeType, 'image/jpeg');
    expect(info.dateTakenMs, isNull);
    expect(info.sizeBytes, 1234);
    expect(info.authority, 'com.whatsapp.provider.media');
  });

  test('copyReturnsTheBytesWritten', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.arguments, <String, Object?>{
        'uri': 'content://photos/1',
        'destPath': '/files/1.jpg',
      });
      return 4096;
    });

    final bytes = await MethodChannelShareSource().copy(
      Uri.parse('content://photos/1'),
      '/files/1.jpg',
    );

    expect(bytes, 4096);
  });

  test('copyFailureThrowsShareCopyException', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'SHARE_COPY_FAILED', message: 'copy failed: no space left');
    });

    await expectLater(
      MethodChannelShareSource().copy(Uri.parse('content://photos/1'), '/files/1.jpg'),
      throwsA(
        isA<ShareCopyException>().having((e) => e.message, 'message', contains('no space left')),
      ),
    );
  });

  test('anAuthorityWithCapitalsGoesBackToAndroidUnchanged', () async {
    // Uri.parse lower-cases it, but Android finds providers by their exact name.
    const original = 'content://com.example.files.FileProvider/DCIM/a.mp4';
    final asked = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'takePending') {
        return <Object?>[original];
      }
      asked.add((call.arguments as Map<Object?, Object?>)['uri']);
      return call.method == 'copy' ? 1 : <Object?, Object?>{'displayName': 'a.mp4'};
    });
    final source = MethodChannelShareSource();

    final uri = (await source.takePending()).single;
    await source.describe(uri);
    await source.copy(uri, '/files/a.mp4');

    expect(asked, <String>[original, original]);
  });

  test('aFullDeviceThrowsShareStorageFullException', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'STORAGE_FULL', message: 'copy failed: ENOSPC');
    });

    await expectLater(
      MethodChannelShareSource().copy(Uri.parse('content://photos/1'), '/files/1.jpg'),
      throwsA(isA<ShareStorageFullException>()),
    );
  });

  test('shareArrivedEmitsOnArrivals', () async {
    final source = MethodChannelShareSource();
    final arrivals = <void>[];
    final subscription = source.arrivals.listen(arrivals.add);

    await messenger.handlePlatformMessage(
      SHARE_METHOD_CHANNEL,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('shareArrived')),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);

    expect(arrivals, hasLength(1));
    await subscription.cancel();
  });
}
