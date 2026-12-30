import 'dart:math' as math;

/// Target aspect ratio (width / height) of the portrait output.
const double PORTRAIT_ASPECT = 9 / 16;

/// How far above 9:16 a source may be and still count as 9:16. It absorbs sizes a pixel or so
/// off (about 2 px of 1080), which the scale-to-fit render letterboxes invisibly; a crop control
/// for such a sliver would only confuse.
const double CROP_ASPECT_TOLERANCE = 0.001;

/// Whether a source is wide enough that the portrait output cuts its sides, so the parent
/// chooses where: landscape and also 3:4 photos or videos. The day editor's drag to frame,
/// the preview and the render all ask this one question.
bool needsHorizontalCrop(int width, int height) {
  if (width <= 0 || height <= 0) {
    return false;
  }
  return width / height > PORTRAIT_ASPECT + CROP_ASPECT_TOLERANCE;
}

/// A rectangle in 0..1 coordinates relative to the source frame.
class NormalizedRect {
  const NormalizedRect(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  @override
  bool operator ==(Object other) {
    return other is NormalizedRect &&
        other.left == left &&
        other.top == top &&
        other.width == width &&
        other.height == height;
  }

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'NormalizedRect($left, $top, $width, $height)';
}

/// Crops a source to 9:16; [cropX] (0..1) positions the window horizontally.
NormalizedRect portraitCrop({required int width, required int height, required double cropX}) {
  final sourceAspect = width / height;
  if (needsHorizontalCrop(width, height)) {
    final cropWidth = PORTRAIT_ASPECT / sourceAspect;
    final left = math.min(1.0, math.max(0.0, cropX)) * (1 - cropWidth);
    return NormalizedRect(left, 0, cropWidth, 1);
  }
  if (sourceAspect < PORTRAIT_ASPECT) {
    final cropHeight = sourceAspect / PORTRAIT_ASPECT;
    return NormalizedRect(0, (1 - cropHeight) / 2, 1, cropHeight);
  }
  return const NormalizedRect(0, 0, 1, 1);
}

/// The crop position after the picture was dragged [dx] logical pixels across a preview that
/// shows only the crop, [previewWidth] wide. The picture follows the finger, so the window moves
/// the other way: the whole picture is `previewWidth / cropWidth` wide there, and the window
/// travels the rest of it from 0 to 1. An item that needs no crop keeps [cropX].
double cropAfterDrag({
  required double cropX,
  required double dx,
  required double previewWidth,
  required int width,
  required int height,
}) {
  if (!needsHorizontalCrop(width, height) || previewWidth <= 0) {
    return cropX;
  }
  final cropWidth = portraitCrop(width: width, height: height, cropX: cropX).width;
  final travel = previewWidth / cropWidth - previewWidth;
  return (cropX - dx / travel).clamp(0.0, 1.0);
}
