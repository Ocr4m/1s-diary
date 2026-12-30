package dev.kidsdiary.app.analysis

import java.nio.FloatBuffer
import java.nio.ShortBuffer
import kotlin.math.min
import kotlin.math.sqrt

/** Accumulates decoded PCM into root-mean-square loudness per score sample, across channels. */
internal class PcmBuckets(private val bucketCount: Int) {

  private val sumOfSquares = DoubleArray(bucketCount)
  private val sampleCounts = LongArray(bucketCount)

  // Reused per buffer: bulk copies are far cheaper than reading a direct buffer per sample.
  private var shorts = ShortArray(0)
  private var floats = FloatArray(0)

  /** Adds interleaved 16-bit samples from the buffer's position, the first frame at [startUs]. */
  fun addPcm16(samples: ShortBuffer, startUs: Long, sampleRate: Int, channelCount: Int) {
    val count = samples.remaining()
    if (shorts.size < count) {
      shorts = ShortArray(count)
    }
    samples.duplicate().get(shorts, 0, count)
    forEachBucketRun(count, startUs, sampleRate, channelCount) { bucket, from, to ->
      var sum = 0.0
      for (index in from until to) {
        val amplitude = shorts[index] / PCM_16_FULL_SCALE
        sum += amplitude * amplitude
      }
      sumOfSquares[bucket] += sum
    }
  }

  /** Adds interleaved float samples from the buffer's position, the first frame at [startUs]. */
  fun addPcmFloat(samples: FloatBuffer, startUs: Long, sampleRate: Int, channelCount: Int) {
    val count = samples.remaining()
    if (floats.size < count) {
      floats = FloatArray(count)
    }
    samples.duplicate().get(floats, 0, count)
    forEachBucketRun(count, startUs, sampleRate, channelCount) { bucket, from, to ->
      var sum = 0.0
      for (index in from until to) {
        val amplitude = floats[index].toDouble()
        sum += amplitude * amplitude
      }
      sumOfSquares[bucket] += sum
    }
  }

  /** RMS amplitude per bucket, 0..1; a bucket without samples is silent. */
  fun rms(): DoubleArray = DoubleArray(bucketCount) { bucket ->
    if (sampleCounts[bucket] == 0L) {
      0.0
    } else {
      sqrt(sumOfSquares[bucket] / sampleCounts[bucket])
    }
  }

  /**
   * Splits [sampleCount] interleaved samples into runs that share a bucket and passes each run's
   * sample index range to [accumulate]. Frame f plays at `startUs + f * 1e6 / sampleRate`.
   * Encoder priming can produce negative timestamps and trailing padding can overrun the clip;
   * both are skipped.
   */
  private inline fun forEachBucketRun(
    sampleCount: Int,
    startUs: Long,
    sampleRate: Int,
    channelCount: Int,
    accumulate: (bucket: Int, from: Int, to: Int) -> Unit,
  ) {
    val frameCount = (sampleCount + channelCount - 1L) / channelCount
    var frame = firstFrameAtOrAfter(0L, startUs, sampleRate)
    while (frame < frameCount) {
      val bucket = ActivityScorer.sampleIndex(startUs + frame * MICROS_PER_SECOND / sampleRate)
      if (bucket >= bucketCount) {
        return
      }
      val bucketEndUs = (bucket + 1L) * ActivityScorer.SAMPLE_US
      val nextFrame = min(frameCount, firstFrameAtOrAfter(bucketEndUs, startUs, sampleRate))
      val from = (frame * channelCount).toInt()
      val to = min(sampleCount.toLong(), nextFrame * channelCount).toInt()
      accumulate(bucket, from, to)
      sampleCounts[bucket] += (to - from).toLong()
      frame = nextFrame
    }
  }

  /** Smallest frame index whose play time is at or after [timeUs] (never negative). */
  private fun firstFrameAtOrAfter(timeUs: Long, startUs: Long, sampleRate: Int): Long {
    val offsetUs = timeUs - startUs
    if (offsetUs <= 0) {
      return 0L
    }
    // Ceiling of offsetUs * sampleRate / 1e6, exact for the floor in the play-time formula.
    return (offsetUs * sampleRate + MICROS_PER_SECOND - 1) / MICROS_PER_SECOND
  }

  private companion object {
    const val MICROS_PER_SECOND = 1_000_000L
    const val PCM_16_FULL_SCALE = 32768.0
  }
}
