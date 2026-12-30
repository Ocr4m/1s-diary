import 'dart:math' as math;

const int CLIP_MS = 1000;
const int SCORE_SAMPLES_PER_SECOND = 4;

/// Milliseconds covered by one score sample.
const int SCORE_SAMPLE_MS = 1000 ~/ SCORE_SAMPLES_PER_SECOND;

/// Start of the most active one-second window, earliest on ties.
int bestStartMs(List<double> scores, int durationMs) {
  if (scores.isEmpty) {
    return clampStartMs((durationMs - CLIP_MS) ~/ 2, durationMs);
  }
  final lastWindowIndex = math.max(0, scores.length - SCORE_SAMPLES_PER_SECOND);
  var bestIndex = 0;
  var bestScore = double.negativeInfinity;
  for (var index = 0; index <= lastWindowIndex; index++) {
    final score = windowScore(scores, index * SCORE_SAMPLE_MS);
    // Strict comparison keeps the earliest window on ties.
    if (score > bestScore) {
      bestScore = score;
      bestIndex = index;
    }
  }
  return clampStartMs(bestIndex * SCORE_SAMPLE_MS, durationMs);
}

int clampStartMs(int startMs, int durationMs) {
  return startMs.clamp(0, math.max(0, durationMs - CLIP_MS));
}

/// Sum of the samples in the one-second window starting at [startMs].
double windowScore(List<double> scores, int startMs) {
  final firstIndex = startMs ~/ SCORE_SAMPLE_MS;
  final endIndex = math.min(firstIndex + SCORE_SAMPLES_PER_SECOND, scores.length);
  var sum = 0.0;
  for (var index = firstIndex; index < endIndex; index++) {
    sum += scores[index];
  }
  return sum;
}
