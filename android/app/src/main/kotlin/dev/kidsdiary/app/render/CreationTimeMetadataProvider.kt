package dev.kidsdiary.app.render

import androidx.media3.common.Metadata
import androidx.media3.container.Mp4TimestampData
import androidx.media3.transformer.InAppMp4Muxer

/**
 * Stamps the month's video with its creation time in the MP4 `mvhd` box. Galleries such as Google
 * Photos date a video by that box, and without it the video landed on a neighbouring month.
 */
class CreationTimeMetadataProvider(
  private val creationTimeEpochMs: Long,
) : InAppMp4Muxer.MetadataProvider {

  override fun updateMetadataEntries(metadataEntries: MutableSet<Metadata.Entry>) {
    // The muxer may already hold the first clip's timestamp; the month's own date must win.
    metadataEntries.removeAll { it is Mp4TimestampData }
    val seconds = mp4Seconds(creationTimeEpochMs)
    metadataEntries.add(Mp4TimestampData(seconds, seconds))
  }

  companion object {
    /** MP4 counts seconds from 1904, not 1970. */
    fun mp4Seconds(epochMs: Long): Long = Mp4TimestampData.unixTimeToMp4TimeSeconds(epochMs)
  }
}
