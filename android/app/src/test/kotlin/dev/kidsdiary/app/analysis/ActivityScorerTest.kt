package dev.kidsdiary.app.analysis

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Test

class ActivityScorerTest {

  @Test
  fun normalizesLoudnessByItsMaximum() {
    val scores = ActivityScorer.score(audioRms = doubleArrayOf(0.0, 2.0, 4.0))

    assertArrayEquals(doubleArrayOf(0.0, 0.5, 1.0), scores, TOLERANCE)
  }

  @Test
  fun silentClipStaysZero() {
    val scores = ActivityScorer.score(audioRms = doubleArrayOf(0.0, 0.0))

    assertArrayEquals(doubleArrayOf(0.0, 0.0), scores, TOLERANCE)
  }

  @Test
  fun emptyInputGivesNoScores() {
    assertEquals(0, ActivityScorer.score(audioRms = doubleArrayOf()).size)
  }

  @Test
  fun sampleConstantsMatchDartSecondPicker() {
    assertEquals(4, ActivityScorer.SAMPLES_PER_SECOND)
    assertEquals(250L, ActivityScorer.SAMPLE_MS)
  }

  @Test
  fun sampleCountCoversTrailingPartialSample() {
    assertEquals(0, ActivityScorer.sampleCount(0L))
    assertEquals(1, ActivityScorer.sampleCount(1L))
    assertEquals(8, ActivityScorer.sampleCount(2000L))
    assertEquals(9, ActivityScorer.sampleCount(2001L))
    assertEquals(9, ActivityScorer.sampleCount(2249L))
  }

  @Test
  fun sampleIndexFloorsToQuarterSeconds() {
    assertEquals(0, ActivityScorer.sampleIndex(0L))
    assertEquals(0, ActivityScorer.sampleIndex(249_999L))
    assertEquals(1, ActivityScorer.sampleIndex(250_000L))
    assertEquals(Int.MAX_VALUE, ActivityScorer.sampleIndex(Long.MAX_VALUE))
  }

  private companion object {
    const val TOLERANCE = 1e-9
  }
}
