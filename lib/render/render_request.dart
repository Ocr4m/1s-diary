import 'dart:math' as math;

import 'package:app/domain/date_label.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/portrait_crop.dart';
import 'package:app/domain/second_picker.dart';

const int OUTPUT_WIDTH = 1080;
const int OUTPUT_HEIGHT = 1920;
const int OUTPUT_FPS = 30;

/// The month's video is dated to the last minute of its last day, local time: galleries then sort
/// it after every day it shows, and no time zone can push it into the neighbouring month.
const int CREATION_HOUR = 23;
const int CREATION_MINUTE = 59;

/// One second of the month video: a clip or a still, already cropped to portrait.
class RenderSegment {
  const RenderSegment({
    required this.path,
    required this.isImage,
    required this.startMs,
    required this.durationMs,
    required this.crop,
    required this.label,
  });

  final String path;
  final bool isImage;
  final int startMs;
  final int durationMs;
  final NormalizedRect crop;
  final String label;

  /// Primitive-only so it can cross a platform MethodChannel.
  Map<String, Object> toMap() {
    return <String, Object>{
      'path': path,
      'isImage': isImage,
      'startMs': startMs,
      'durationMs': durationMs,
      'crop': <String, Object>{
        'left': crop.left,
        'top': crop.top,
        'width': crop.width,
        'height': crop.height,
      },
      'label': label,
    };
  }
}

class RenderRequest {
  const RenderRequest({
    required this.segments,
    required this.outputPath,
    required this.creationTimeEpochMs,
    this.width = OUTPUT_WIDTH,
    this.height = OUTPUT_HEIGHT,
    this.fps = OUTPUT_FPS,
  });

  final List<RenderSegment> segments;
  final String outputPath;

  /// Written into the MP4 as its creation time; UTC milliseconds since 1970.
  final int creationTimeEpochMs;
  final int width;
  final int height;
  final int fps;

  Map<String, Object> toMap() {
    return <String, Object>{
      'segments': <Object>[for (final segment in segments) segment.toMap()],
      'outputPath': outputPath,
      'creationTimeEpochMs': creationTimeEpochMs,
      'width': width,
      'height': height,
      'fps': fps,
    };
  }
}

/// The plan cannot become a video, e.g. a clip lost its video file; rendering again won't help.
class RenderPlanException implements Exception {
  const RenderPlanException(this.message);

  final String message;

  @override
  String toString() => 'RenderPlanException: $message';
}

/// Segments follow day order; days without an item are skipped. [offsetAt] is the phone's time
/// zone, which decides the UTC instant of the video's creation time.
///
/// Throws [RenderPlanException] when a moving item has no video file.
RenderRequest buildRenderRequest(
  MonthPlan plan, {
  required String locale,
  required String outputPath,
  required OffsetAt offsetAt,
}) {
  final segments = <RenderSegment>[];
  for (final day in plan.days) {
    final slot = plan.slots[day];
    if (slot == null) {
      continue;
    }
    final item = plan.items[slot.itemKey]!;
    final crop = portraitCrop(width: item.width, height: item.height, cropX: slot.cropX);
    final label = dateLabel(day, locale);
    final remainingMs = item.durationMs - slot.startMs;
    // A broken clip can report no length. Its still keeps one bad file from blocking the month.
    if (item.isMoving && remainingMs > 0) {
      final videoPath = item.videoPath;
      if (videoPath == null) {
        throw RenderPlanException('Moving item ${item.key} has no videoPath');
      }
      segments.add(
        RenderSegment(
          path: videoPath,
          isImage: false,
          startMs: slot.startMs,
          durationMs: math.min(CLIP_MS, remainingMs),
          crop: crop,
          label: label,
        ),
      );
    } else {
      segments.add(
        RenderSegment(
          path: item.stillPath,
          isImage: true,
          startMs: 0,
          durationMs: CLIP_MS,
          crop: crop,
          label: label,
        ),
      );
    }
  }
  return RenderRequest(
    segments: segments,
    outputPath: outputPath,
    creationTimeEpochMs: _creationTimeOf(plan, offsetAt).millisecondsSinceEpoch,
  );
}

DateTime _creationTimeOf(MonthPlan plan, OffsetAt offsetAt) {
  final lastDay = LocalDate.daysInMonth(plan.year, plan.month);
  final wallClockAsUtc = DateTime.utc(
    plan.year,
    plan.month,
    lastDay,
    CREATION_HOUR,
    CREATION_MINUTE,
  );
  // The offset depends on the instant; asking again at the first guess settles a DST change.
  final firstGuess = wallClockAsUtc.subtract(offsetAt(wallClockAsUtc));
  return wallClockAsUtc.subtract(offsetAt(firstGuess));
}
