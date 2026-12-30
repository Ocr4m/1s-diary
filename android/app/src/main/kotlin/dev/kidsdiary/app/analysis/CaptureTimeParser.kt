package dev.kidsdiary.app.analysis

import java.time.DateTimeException
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter

/** Turns the date strings found in image and video metadata into epoch milliseconds. */
internal object CaptureTimeParser {

  private val EXIF_FORMAT = DateTimeFormatter.ofPattern("yyyy:MM:dd HH:mm:ss")
  private val VIDEO_FORMAT = DateTimeFormatter.ofPattern("yyyyMMdd'T'HHmmss[.SSS]'Z'")

  /**
   * EXIF `DateTimeOriginal` read at [offset] (`+02:00`); without a usable offset the time is read
   * in [fallbackZone], since EXIF has no zone of its own. Null when unparseable.
   */
  fun exif(dateTime: String?, offset: String?, fallbackZone: ZoneId): Long? {
    if (dateTime.isNullOrBlank()) {
      return null
    }
    return try {
      val local = LocalDateTime.parse(dateTime.trim(), EXIF_FORMAT)
      val zone = offset?.trim()?.takeIf { it.isNotEmpty() }?.let { zoneOrNull(it) } ?: fallbackZone
      local.atZone(zone).toInstant().toEpochMilli()
    } catch (e: DateTimeException) {
      null
    }
  }

  /**
   * A container date such as `20261021T055809.000Z` (UTC). Null when unparseable or when it is
   * the 1970 placeholder that encoders write for "unknown".
   */
  fun video(date: String?): Long? {
    if (date.isNullOrBlank()) {
      return null
    }
    return try {
      val millis = LocalDateTime.parse(date.trim(), VIDEO_FORMAT)
        .toInstant(ZoneOffset.UTC)
        .toEpochMilli()
      // Zero (and the 1904 MP4 epoch, which is negative) means the encoder wrote no date.
      if (millis <= 0L) null else millis
    } catch (e: DateTimeException) {
      null
    }
  }

  private fun zoneOrNull(offset: String): ZoneOffset? {
    return try {
      ZoneOffset.of(offset)
    } catch (e: DateTimeException) {
      null
    }
  }
}
