package dev.kidsdiary.app.analysis

import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CaptureTimeParserTest {

  private val berlin = ZoneId.of("Europe/Berlin")

  @Test
  fun exifWithOffsetIgnoresTheFallbackZone() {
    val millis = CaptureTimeParser.exif("2026:10:20 07:50:09", "+02:00", ZoneId.of("UTC"))

    assertEquals(1792475409000L, millis)
  }

  @Test
  fun exifWithoutOffsetIsReadInTheFallbackZone() {
    val millis = CaptureTimeParser.exif("2026:10:20 07:50:09", null, berlin)

    assertEquals(1792475409000L, millis)
  }

  @Test
  fun exifWithGarbageOffsetUsesTheFallbackZone() {
    val millis = CaptureTimeParser.exif("2026:10:20 07:50:09", "nonsense", berlin)

    assertEquals(1792475409000L, millis)
  }

  @Test
  fun exifUnparseableIsNull() {
    assertNull(CaptureTimeParser.exif("0000:00:00 00:00:00", null, berlin))
    assertNull(CaptureTimeParser.exif("yesterday", null, berlin))
    assertNull(CaptureTimeParser.exif(null, null, berlin))
  }

  @Test
  fun videoDateIsUtc() {
    assertEquals(1792475409000L, CaptureTimeParser.video("20261020T055009.000Z"))
    assertEquals(1792475409000L, CaptureTimeParser.video("20261020T055009Z"))
  }

  @Test
  fun videoPlaceholderAndGarbageAreNull() {
    assertNull(CaptureTimeParser.video("19700101T000000.000Z"))
    assertNull(CaptureTimeParser.video("19040101T000000.000Z"))
    assertNull(CaptureTimeParser.video("sometime"))
    assertNull(CaptureTimeParser.video(null))
  }
}
