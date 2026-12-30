import 'dart:convert';
import 'dart:io';

import 'test_media.g.dart';

/// Writes one of the synthetic test media (see tool/make_test_assets.sh) to a real file, since
/// the native side reads from paths. The media is compiled into the integration test rather than
/// bundled as app assets, which would ship it in every APK.
Future<String> copyAsset(String name, Directory target) async {
  final encoded = TEST_MEDIA_BASE64[name];
  if (encoded == null) {
    throw ArgumentError.value(name, 'name', 'No such test media');
  }
  final file = File('${target.path}/$name');
  await file.writeAsBytes(base64Decode(encoded));
  return file.path;
}
