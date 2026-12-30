import 'dart:async';

import 'package:flutter/services.dart';

const String SHARE_METHOD_CHANNEL = 'kidsdiary/share';

/// What the sharing app told us about one item.
class SharedItemInfo {
  const SharedItemInfo({
    required this.displayName,
    this.mimeType,
    this.dateTakenMs,
    this.sizeBytes,
    this.authority,
  });

  final String displayName;
  final String? mimeType;

  /// Epoch milliseconds UTC; null when the sharing app gave none.
  final int? dateTakenMs;

  /// The original's size (`_size`), so only an upper bound for cloud items.
  final int? sizeBytes;

  /// The content URI's authority, which names the sharing app's provider, e.g.
  /// `com.whatsapp.provider.media`; null when the URI has none.
  final String? authority;
}

/// Photos and videos other apps share with this one.
abstract class ShareSource {
  /// The URIs shared since the last call; the native queue is emptied.
  Future<List<Uri>> takePending();

  /// Fires when a share arrives while the app is already running.
  Stream<void> get arrivals;

  Future<SharedItemInfo> describe(Uri uri);

  /// Copies the item's bytes to [destPath] and returns how many were written.
  Future<int> copy(Uri uri, String destPath);
}

class ShareCopyException implements Exception {
  const ShareCopyException(this.message);

  final String message;

  @override
  String toString() => 'ShareCopyException: $message';
}

/// Reads shares through the native side registered in `MainActivity`.
class MethodChannelShareSource implements ShareSource {
  MethodChannelShareSource({
    MethodChannel methodChannel = const MethodChannel(SHARE_METHOD_CHANNEL),
  }) : _channel = methodChannel {
    _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;
  final StreamController<void> _arrivals = StreamController<void>.broadcast();

  @override
  Stream<void> get arrivals => _arrivals.stream;

  @override
  Future<List<Uri>> takePending() async {
    final reply = await _invoke('takePending', null);
    return _parse('takePending', () {
      return List<Uri>.unmodifiable(
        (reply as List<Object?>).map((uri) => Uri.parse(uri as String)),
      );
    });
  }

  @override
  Future<SharedItemInfo> describe(Uri uri) async {
    final reply = await _invoke('describe', <String, Object?>{'uri': uri.toString()});
    return _parse('describe', () {
      final map = reply as Map<Object?, Object?>;
      return SharedItemInfo(
        displayName: map['displayName'] as String,
        mimeType: map['mimeType'] as String?,
        dateTakenMs: map['dateTakenMs'] as int?,
        sizeBytes: map['sizeBytes'] as int?,
        authority: map['authority'] as String?,
      );
    });
  }

  @override
  Future<int> copy(Uri uri, String destPath) async {
    final reply = await _invoke('copy', <String, Object?>{
      'uri': uri.toString(),
      'destPath': destPath,
    });
    return _parse('copy', () => reply as int);
  }

  Future<void> _onCall(MethodCall call) async {
    if (call.method == 'shareArrived') {
      _arrivals.add(null);
    }
  }

  /// Invokes [method] untyped, so every cast of the reply happens inside [_parse].
  Future<Object> _invoke(String method, Map<String, Object?>? arguments) async {
    final Object? reply;
    try {
      reply = await _channel.invokeMethod<Object?>(method, arguments);
    } on PlatformException catch (error) {
      throw ShareCopyException(error.message ?? error.code);
    } on MissingPluginException catch (error) {
      throw ShareCopyException('No native share support for $method: ${error.message}');
    }
    if (reply == null) {
      throw ShareCopyException('$method returned no result');
    }
    return reply;
  }

  /// Turns a reply that doesn't have the agreed shape into a typed failure instead of a crash.
  T _parse<T>(String method, T Function() build) {
    try {
      return build();
    } on TypeError catch (error) {
      throw ShareCopyException('$method returned a malformed result: $error');
    }
  }
}
