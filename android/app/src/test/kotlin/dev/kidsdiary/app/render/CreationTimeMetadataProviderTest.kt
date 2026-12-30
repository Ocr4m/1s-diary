package dev.kidsdiary.app.render

import androidx.media3.common.Metadata
import androidx.media3.container.Mp4TimestampData
import java.time.Instant
import org.junit.Assert.assertEquals
import org.junit.Test

class CreationTimeMetadataProviderTest {

  @Test
  fun convertsUnixMillisToSecondsSinceTheMp4Epoch() {
    val unixSeconds = Instant.parse("2026-10-31T22:59:00Z").epochSecond

    val mp4Seconds = CreationTimeMetadataProvider.mp4Seconds(unixSeconds * MILLIS_PER_SECOND)

    assertEquals(unixSeconds + SECONDS_FROM_1904_TO_1970, mp4Seconds)
  }

  @Test
  fun stampsCreationAndModificationTime() {
    val entries = mutableSetOf<Metadata.Entry>()

    CreationTimeMetadataProvider(CREATION_TIME_MS).updateMetadataEntries(entries)

    val expected = CreationTimeMetadataProvider.mp4Seconds(CREATION_TIME_MS)
    assertEquals(setOf(Mp4TimestampData(expected, expected)), entries)
  }

  @Test
  fun replacesTheTimestampTakenFromAnInputClip() {
    val entries = mutableSetOf<Metadata.Entry>(Mp4TimestampData(INPUT_SECONDS, INPUT_SECONDS))

    CreationTimeMetadataProvider(CREATION_TIME_MS).updateMetadataEntries(entries)

    val stamp = entries.filterIsInstance<Mp4TimestampData>().single()
    val expected = CreationTimeMetadataProvider.mp4Seconds(CREATION_TIME_MS)
    assertEquals(expected, stamp.creationTimestampSeconds)
  }

  private companion object {
    const val MILLIS_PER_SECOND = 1000L
    // 66 years from 1904 to 1970, 17 of them leap years.
    const val SECONDS_FROM_1904_TO_1970 = (66L * 365 + 17) * 24 * 60 * 60
    val CREATION_TIME_MS = Instant.parse("2026-09-30T21:59:00Z").toEpochMilli()
    const val INPUT_SECONDS = 3_000_000_000L
  }
}
