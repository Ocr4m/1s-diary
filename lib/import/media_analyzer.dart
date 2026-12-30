/// Reads what the app needs to know about downloaded media.
abstract class MediaAnalyzer {
  /// Display size, duration and per-quarter-second loudness scores of the video at [path].
  Future<VideoAnalysis> analyzeVideo(String path);

  /// Size of the image at [path] as displayed, with EXIF orientation applied.
  Future<ImageSize> probeImage(String path);

  /// Duration, display size and audio presence of the video at [path].
  Future<ProbeResult> probe(String path);

  /// Writes [count] evenly spaced JPEG frames, [heightPx] high, into [outDir]; returns their
  /// paths in time order.
  Future<List<String>> filmstrip(
    String path, {
    required int count,
    required int heightPx,
    required String outDir,
  });

  /// Writes one JPEG frame of the video at [path], [heightPx] high, to [destPath]. [atMs] past
  /// the end is clamped to the video's duration.
  Future<void> writeFrame(String path, String destPath, {required int atMs, required int heightPx});

  /// The capture time stored in the file itself (EXIF for images, container date for videos), in
  /// UTC; null when absent or unreadable.
  Future<DateTime?> embeddedCaptureTime(String path);

  /// Free bytes on the volume holding the app's data directory.
  Future<int> freeBytes();
}

class VideoAnalysis {
  const VideoAnalysis({
    required this.durationMs,
    required this.displayWidth,
    required this.displayHeight,
    required this.scores,
  });

  final int durationMs;

  /// Display orientation, rotation already applied.
  final int displayWidth;
  final int displayHeight;

  /// `SCORE_SAMPLES_PER_SECOND` audio-loudness scores per second, each in 0..1 (all zero when
  /// the clip is silent or its audio is unreadable).
  final List<double> scores;
}

class ImageSize {
  const ImageSize({required this.displayWidth, required this.displayHeight});

  final int displayWidth;
  final int displayHeight;

  @override
  bool operator ==(Object other) {
    return other is ImageSize &&
        other.displayWidth == displayWidth &&
        other.displayHeight == displayHeight;
  }

  @override
  int get hashCode => Object.hash(displayWidth, displayHeight);

  @override
  String toString() => 'ImageSize(${displayWidth}x$displayHeight)';
}

class ProbeResult {
  const ProbeResult({
    required this.durationMs,
    required this.width,
    required this.height,
    required this.hasAudio,
  });

  final int durationMs;

  /// Display orientation, rotation already applied.
  final int width;
  final int height;
  final bool hasAudio;

  @override
  bool operator ==(Object other) {
    return other is ProbeResult &&
        other.durationMs == durationMs &&
        other.width == width &&
        other.height == height &&
        other.hasAudio == hasAudio;
  }

  @override
  int get hashCode => Object.hash(durationMs, width, height, hasAudio);

  @override
  String toString() => 'ProbeResult(${width}x$height, $durationMs ms, hasAudio: $hasAudio)';
}

class MediaAnalysisException implements Exception {
  const MediaAnalysisException(this.message);

  final String message;

  @override
  String toString() => 'MediaAnalysisException: $message';
}
