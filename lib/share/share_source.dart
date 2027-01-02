import 'dart:async';

import 'package:flutter/services.dart';

const String SHARE_METHOD_CHANNEL = 'kidsdiary/share';

/// The native side's error code for a device that ran out of space.
const String _STORAGE_FULL_CODE = 'STORAGE_FULL';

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

/// The device ran out of space during the copy, so the sharing app is not to blame.
class ShareStorageFullException extends ShareCopyException {
  const ShareStorageFullException(super.message);
}

/// Reads shares through the native side registered in `MainActivity`.
class MethodChannelShareSource implements ShareSource {
  MethodChannelShareSource({
    MethodChannel methodChannel = const MethodChannel(SHARE_METHOD_CHANNEL),
  }) : _channel = methodChannel {
    _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;

  /// Each URI as Android wrote it. [Uri] lower-cases the authority, but Android finds a provider,
  /// and the read permission for it, only by the exact name.
  final Map<Uri, String> _originals = <Uri, String>{};
  final StreamController<void> _arrivals = StreamController<void>.broadcast();

  @override
  Stream<void> get arrivals => _arrivals.stream;

  @override
  Future<List<Uri>> takePending() async {
    final reply = await _invoke('takePending', null);
    return _parse('takePending', () {
      return List<Uri>.unmodifiable(<Uri>[
        for (final original in (reply as List<Object?>).cast<String>()) _remember(original),
      ]);
    });
  }

  @override
  Future<SharedItemInfo> describe(Uri uri) async {
    final reply = await _invoke('describe', <String, Object?>{'uri': _originalOf(uri)});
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
      'uri': _originalOf(uri),
      'destPath': destPath,
    });
    return _parse('copy', () => reply as int);
  }

  Uri _remember(String original) {
    final uri = Uri.parse(original);
    _originals[uri] = original;
    return uri;
  }

  String _originalOf(Uri uri) => _originals[uri] ?? uri.toString();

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
      final message = error.message ?? error.code;
      throw error.code == _STORAGE_FULL_CODE
          ? ShareStorageFullException(message)
          : ShareCopyException(message);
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
