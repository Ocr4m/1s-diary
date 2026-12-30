package dev.kidsdiary.app.analysis

/**
 * Turns per-sample audio loudness into 0..1 activity scores, which the Dart second picker scans
 * for the most interesting one-second window, and owns the sample timing both sides share.
 */
object ActivityScorer {

  /** Must match `SCORE_SAMPLES_PER_SECOND` in lib/domain/second_picker.dart. */
  const val SAMPLES_PER_SECOND = 4

  /** Must match `SCORE_SAMPLE_MS` in lib/domain/second_picker.dart. */
  const val SAMPLE_MS = 1000L / SAMPLES_PER_SECOND

  const val SAMPLE_US = SAMPLE_MS * 1000L

  /**
   * Normalizes [audioRms] by its own maximum, so quiet and loud clips both give a full-range
   * curve. A silent clip stays all zeros instead of dividing by zero.
   */
  fun score(audioRms: DoubleArray): DoubleArray {
    val max = audioRms.maxOrNull() ?: 0.0
    if (max <= 0.0) {
      return DoubleArray(audioRms.size)
    }
    return DoubleArray(audioRms.size) { index -> audioRms[index] / max }
  }

  /** Samples covering a clip of [durationMs]; a trailing partial sample still counts. */
  fun sampleCount(durationMs: Long): Int {
    return ((durationMs + SAMPLE_MS - 1) / SAMPLE_MS).toInt()
  }

  /** Sample holding the media time [timeUs] (non-negative), saturating instead of overflowing. */
  fun sampleIndex(timeUs: Long): Int {
    return (timeUs / SAMPLE_US).coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
  }
}
