package dev.kidsdiary.app.render

import androidx.media3.common.MimeTypes

/** Codec and requested bitrate of the month's video. */
data class VideoFormat(val mimeType: String, val bitrate: Int) {

  companion object {
    /** HEVC keeps 1080x1920 at 30 fps looking like H.264 at twice the bitrate. */
    const val HEVC_BITRATE = 8_000_000
    const val H264_BITRATE = 16_000_000

    /**
     * Decided before the render starts, so a phone without an HEVC encoder still gets a video
     * instead of an export error.
     */
    fun forEncoders(hevcSupported: Boolean): VideoFormat {
      return if (hevcSupported) {
        VideoFormat(MimeTypes.VIDEO_H265, HEVC_BITRATE)
      } else {
        VideoFormat(MimeTypes.VIDEO_H264, H264_BITRATE)
      }
    }
  }
}
