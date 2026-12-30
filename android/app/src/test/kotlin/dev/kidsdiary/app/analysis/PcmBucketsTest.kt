package dev.kidsdiary.app.analysis

import java.nio.FloatBuffer
import java.nio.ShortBuffer
import org.junit.Assert.assertArrayEquals
import org.junit.Test

class PcmBucketsTest {

  @Test
  fun stereoFramesShareTheirBucket() {
    val buckets = PcmBuckets(bucketCount = 2)
    // Two frames per bucket: frames 0-1 land in bucket 0, frames 2-3 in bucket 1.
    val samples = shortArrayOf(HALF, HALF, HALF, HALF, FULL, MINUS_FULL, FULL, MINUS_FULL)

    buckets.addPcm16(ShortBuffer.wrap(samples), startUs = 0L, sampleRate = 8, channelCount = 2)

    assertArrayEquals(doubleArrayOf(0.5, FULL / PCM_16_SCALE), buckets.rms(), TOLERANCE)
  }

  @Test
  fun negativeTimestampsAreIgnored() {
    val buckets = PcmBuckets(bucketCount = 2)
    // Mono at 4 frames per second: one frame per bucket, starting a quarter second early.
    val samples = floatArrayOf(1.0f, 0.5f, 0.25f)

    buckets.addPcmFloat(FloatBuffer.wrap(samples), startUs = -250_000L, sampleRate = 4,
      channelCount = 1)

    assertArrayEquals(doubleArrayOf(0.5, 0.25), buckets.rms(), TOLERANCE)
  }

  @Test
  fun samplesPastTheLastBucketAreIgnored() {
    val buckets = PcmBuckets(bucketCount = 1)
    val samples = floatArrayOf(0.5f, 1.0f, 1.0f)

    buckets.addPcmFloat(FloatBuffer.wrap(samples), startUs = 0L, sampleRate = 4, channelCount = 1)

    assertArrayEquals(doubleArrayOf(0.5), buckets.rms(), TOLERANCE)
  }

  @Test
  fun bucketsWithoutSamplesAreSilent() {
    val buckets = PcmBuckets(bucketCount = 3)

    buckets.addPcmFloat(FloatBuffer.wrap(floatArrayOf(0.5f)), startUs = 250_000L, sampleRate = 4,
      channelCount = 1)

    assertArrayEquals(doubleArrayOf(0.0, 0.5, 0.0), buckets.rms(), TOLERANCE)
  }

  @Test
  fun bufferPositionIsHonoured() {
    val buckets = PcmBuckets(bucketCount = 1)
    val samples = FloatBuffer.wrap(floatArrayOf(1.0f, 0.5f))
    samples.position(1)

    buckets.addPcmFloat(samples, startUs = 0L, sampleRate = 4, channelCount = 1)

    assertArrayEquals(doubleArrayOf(0.5), buckets.rms(), TOLERANCE)
  }

  @Test
  fun bucketRunsMatchPerFrameTimingAtOddOffsets() {
    val sampleRate = 44_100
    val channelCount = 2
    val startUs = 123_457L
    val bucketCount = 3
    val samples = ShortArray(60_000) { index -> ((index * 7919) % 65_536 - 32_768).toShort() }
    val buckets = PcmBuckets(bucketCount)

    buckets.addPcm16(ShortBuffer.wrap(samples), startUs, sampleRate, channelCount)

    assertArrayEquals(
      perFrameRms(samples, startUs, sampleRate, channelCount, bucketCount),
      buckets.rms(),
      TOLERANCE,
    )
  }

  /** Straightforward reference: place every sample by its own frame's play time. */
  private fun perFrameRms(
    samples: ShortArray,
    startUs: Long,
    sampleRate: Int,
    channelCount: Int,
    bucketCount: Int,
  ): DoubleArray {
    val sums = DoubleArray(bucketCount)
    val counts = IntArray(bucketCount)
    for (index in samples.indices) {
      val timeUs = startUs + (index / channelCount) * 1_000_000L / sampleRate
      val bucket = (timeUs / 250_000L).toInt()
      if (timeUs >= 0 && bucket < bucketCount) {
        val amplitude = samples[index] / PCM_16_SCALE
        sums[bucket] += amplitude * amplitude
        counts[bucket]++
      }
    }
    return DoubleArray(bucketCount) { bucket ->
      if (counts[bucket] == 0) 0.0 else Math.sqrt(sums[bucket] / counts[bucket])
    }
  }

  private companion object {
    const val TOLERANCE = 1e-9
    const val PCM_16_SCALE = 32768.0
    const val HALF: Short = 16384
    const val FULL: Short = 32767
    const val MINUS_FULL: Short = -32767
  }
}
