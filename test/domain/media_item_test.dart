import 'package:app/domain/media_item.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('copyWithChangesOnlyTheGivenFields', () {
    final original = item('a', at(3), MediaKind.video, scores: const <double>[0.5]);

    final moved = original.copyWith(dateUncertain: true, createTimeUtc: at(5));
    final same = moved.copyWith();

    expect(original.dateUncertain, isFalse);
    expect(moved.dateUncertain, isTrue);
    expect(moved.createTimeUtc, at(5));
    expect(moved.key, original.key);
    expect(moved.kind, original.kind);
    expect(moved.filename, original.filename);
    expect(moved.width, original.width);
    expect(moved.height, original.height);
    expect(moved.durationMs, original.durationMs);
    expect(moved.scores, original.scores);
    expect(moved.videoPath, original.videoPath);
    expect(moved.stillPath, original.stillPath);
    expect(same.dateUncertain, isTrue);
    expect(same.createTimeUtc, at(5));
  });

  test('sameTimeShapeAndLengthIsTheSameCapture', () {
    final named = item('PXL_1.mp4', at(3), MediaKind.video);
    final renamed = item('video.mp4', at(3), MediaKind.video);

    expect(named.isSameCaptureAs(renamed), isTrue);
  });

  // Two WhatsApp clips received on one day are both put at its guessed noon; that shared time
  // says nothing about them being one clip.
  test('guessedTimesAreNoEvidenceOfTheSameCapture', () {
    final first = item('VID-20261003-WA0001.mp4', at(3, 10), MediaKind.video);
    final second = item('VID-20261003-WA0002.mp4', at(3, 10), MediaKind.video);

    expect(
      first.copyWith(dateUncertain: true).isSameCaptureAs(second.copyWith(dateUncertain: true)),
      isFalse,
    );
    expect(first.copyWith(dateUncertain: true).isSameCaptureAs(second), isFalse);
  });
}
