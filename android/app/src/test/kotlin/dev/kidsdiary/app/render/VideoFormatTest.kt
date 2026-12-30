package dev.kidsdiary.app.render

import androidx.media3.common.MimeTypes
import org.junit.Assert.assertEquals
import org.junit.Test

class VideoFormatTest {

  @Test
  fun hevcAtEightMegabitsWhenTheDeviceHasAnHevcEncoder() {
    val format = VideoFormat.forEncoders(hevcSupported = true)

    assertEquals(VideoFormat(MimeTypes.VIDEO_H265, 8_000_000), format)
  }

  @Test
  fun h264AtSixteenMegabitsWithoutAnHevcEncoder() {
    val format = VideoFormat.forEncoders(hevcSupported = false)

    assertEquals(VideoFormat(MimeTypes.VIDEO_H264, 16_000_000), format)
  }
}
