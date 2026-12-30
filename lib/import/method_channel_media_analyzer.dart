import 'package:app/import/media_analyzer.dart';
import 'package:flutter/services.dart';

const String ANALYSIS_METHOD_CHANNEL = 'kidsdiary/analysis';

/// Analyzes media through the native analyzer registered in `MainActivity`.
class MethodChannelMediaAnalyzer implements MediaAnalyzer {
  const MethodChannelMediaAnalyzer({
    this.methodChannel = const MethodChannel(ANALYSIS_METHOD_CHANNEL),
  });

  final MethodChannel methodChannel;

  @override
  Future<VideoAnalysis> analyzeVideo(String path) async {
    final reply = await _invoke('analyzeVideo', <String, Object?>{'path': path});
    return _parse('analyzeVideo', () {
      final map = reply as Map<Object?, Object?>;
      final scores = map['scores'] as List<Object?>;
      return VideoAnalysis(
        durationMs: map['durationMs'] as int,
        displayWidth: map['displayWidth'] as int,
        displayHeight: map['displayHeight'] as int,
        scores: List<double>.unmodifiable(scores.map((score) => (score as num).toDouble())),
      );
    });
  }

  @override
  Future<ImageSize> probeImage(String path) async {
    final reply = await _invoke('probeImage', <String, Object?>{'path': path});
    return _parse('probeImage', () {
      final map = reply as Map<Object?, Object?>;
      return ImageSize(
        displayWidth: map['displayWidth'] as int,
        displayHeight: map['displayHeight'] as int,
      );
    });
  }

  @override
  Future<ProbeResult> probe(String path) async {
    final reply = await _invoke('probe', <String, Object?>{'path': path});
    return _parse('probe', () {
      final map = reply as Map<Object?, Object?>;
      return ProbeResult(
        durationMs: map['durationMs'] as int,
        width: map['width'] as int,
        height: map['height'] as int,
        hasAudio: map['hasAudio'] as bool,
      );
    });
  }

  @override
  Future<List<String>> filmstrip(
    String path, {
    required int count,
    required int heightPx,
    required String outDir,
  }) async {
    final reply = await _invoke('filmstrip', <String, Object?>{
      'path': path,
      'count': count,
      'heightPx': heightPx,
      'outDir': outDir,
    });
    return _parse(
      'filmstrip',
      () => List<String>.unmodifiable((reply as List<Object?>).map((frame) => frame as String)),
    );
  }

  @override
  Future<void> writeFrame(
    String path,
    String destPath, {
    required int atMs,
    required int heightPx,
  }) async {
    await _invoke('writeFrame', <String, Object?>{
      'path': path,
      'destPath': destPath,
      'atMs': atMs,
      'heightPx': heightPx,
    });
  }

  @override
  Future<DateTime?> embeddedCaptureTime(String path) async {
    final Object? reply;
    try {
      reply = await methodChannel.invokeMethod<Object?>('embeddedCaptureTime', <String, Object?>{
        'path': path,
      });
    } on PlatformException catch (error) {
      throw MediaAnalysisException(error.message ?? error.code);
    } on MissingPluginException catch (error) {
      throw MediaAnalysisException(
        'No native media analyzer for embeddedCaptureTime: ${error.message}',
      );
    }
    // Unlike the other methods, null is a valid answer: the file carries no date.
    if (reply == null) {
      return null;
    }
    return _parse(
      'embeddedCaptureTime',
      () => DateTime.fromMillisecondsSinceEpoch(reply as int, isUtc: true),
    );
  }

  @override
  Future<int> freeBytes() async {
    final reply = await _invoke('freeBytes', null);
    return _parse('freeBytes', () => reply as int);
  }

  /// Invokes [method] untyped, so every cast of the reply happens inside [_parse].
  Future<Object> _invoke(String method, Map<String, Object?>? arguments) async {
    final Object? reply;
    try {
      reply = await methodChannel.invokeMethod<Object?>(method, arguments);
    } on PlatformException catch (error) {
      throw MediaAnalysisException(error.message ?? error.code);
    } on MissingPluginException catch (error) {
      throw MediaAnalysisException('No native media analyzer for $method: ${error.message}');
    }
    if (reply == null) {
      throw MediaAnalysisException('$method returned no result');
    }
    return reply;
  }

  /// Turns a reply that doesn't have the agreed shape into a typed failure instead of a crash.
  T _parse<T>(String method, T Function() build) {
    try {
      return build();
    } on TypeError catch (error) {
      throw MediaAnalysisException('$method returned a malformed result: $error');
    }
  }
}
