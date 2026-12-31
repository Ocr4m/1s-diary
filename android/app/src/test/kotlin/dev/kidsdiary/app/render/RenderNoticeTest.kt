package dev.kidsdiary.app.render

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class RenderNoticeTest {

  @Test
  fun fromMapReadsEveryText() {
    val notice = RenderNotice.fromMap(NOTICE_MAP)

    assertEquals(
      RenderNotice(
        progressChannelName = "Making videos",
        resultChannelName = "Finished videos",
        title = "Mia · October 2026",
        progressText = "Rendering the video…",
        doneTitle = "October 2026 is ready",
        doneText = "Tap to watch it.",
        failedText = "The video couldn't be made.",
      ),
      notice,
    )
  }

  @Test
  fun aMissingTextIsRejected() {
    assertThrows(IllegalArgumentException::class.java) {
      RenderNotice.fromMap(NOTICE_MAP - "doneTitle")
    }
  }

  @Test
  fun aBlankTitleIsRejected() {
    assertThrows(IllegalArgumentException::class.java) {
      RenderNotice.fromMap(NOTICE_MAP + ("title" to " "))
    }
  }

  companion object {
    val NOTICE_MAP: Map<String, Any> = mapOf(
      "progressChannelName" to "Making videos",
      "resultChannelName" to "Finished videos",
      "title" to "Mia · October 2026",
      "progressText" to "Rendering the video…",
      "doneTitle" to "October 2026 is ready",
      "doneText" to "Tap to watch it.",
      "failedText" to "The video couldn't be made.",
    )
  }
}
