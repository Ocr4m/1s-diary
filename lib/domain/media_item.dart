enum MediaKind { video, motionPhoto, photo }

/// How far two lengths of one clip may differ, e.g. after Google Photos re-encodes it.
const int SAME_CLIP_DURATION_TOLERANCE_MS = 1000;

/// A Google Photos item; identity is given by [key].
class MediaItem {
  const MediaItem({
    required this.key,
    required this.createTimeUtc,
    required this.kind,
    required this.filename,
    required this.width,
    required this.height,
    required this.durationMs,
    required this.scores,
    required this.videoPath,
    required this.stillPath,
    this.dateUncertain = false,
  });

  final String key;
  final DateTime createTimeUtc;
  final MediaKind kind;
  final String filename;

  /// Display orientation, rotation already applied.
  final int width;
  final int height;

  /// Zero for photos.
  final int durationMs;

  /// Four scores per second, each in 0..1; empty for photos.
  final List<double> scores;
  final String? videoPath;
  final String stillPath;

  /// Whether [createTimeUtc] is a guess, e.g. from a WhatsApp name that holds only the day the
  /// file was sent; the parent confirms or moves such an item.
  final bool dateUncertain;

  bool get isMoving => kind != MediaKind.photo;

  MediaItem copyWith({bool? dateUncertain, DateTime? createTimeUtc}) {
    return MediaItem(
      key: key,
      createTimeUtc: createTimeUtc ?? this.createTimeUtc,
      kind: kind,
      filename: filename,
      width: width,
      height: height,
      durationMs: durationMs,
      scores: scores,
      videoPath: videoPath,
      stillPath: stillPath,
      dateUncertain: dateUncertain ?? this.dateUncertain,
    );
  }

  /// Whether [other] is this same video under another key: Google Photos names one clip
  /// "PXL_….mp4" in one share and "video.mp4" in another, while its capture time, shape and
  /// length stay. Only videos: photos keep their names (and burst frames share a second).
  /// Two parents filming the same second with the same settings would still count as one;
  /// for a one-second diary that moment is kept once. A guessed time is no such evidence:
  /// every WhatsApp clip of one day is guessed at the same noon.
  bool isSameCaptureAs(MediaItem other) {
    return kind == MediaKind.video &&
        other.kind == MediaKind.video &&
        !dateUncertain &&
        !other.dateUncertain &&
        createTimeUtc == other.createTimeUtc &&
        // Same shape, not same size: a cloud copy may arrive re-encoded to 1080p.
        width * other.height == other.width * height &&
        (durationMs - other.durationMs).abs() <= SAME_CLIP_DURATION_TOLERANCE_MS;
  }
}
