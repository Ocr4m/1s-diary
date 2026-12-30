package dev.kidsdiary.app.export

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ShareFileNamesTest {

  @Test
  fun aMonthVideoNameIsOneFile() {
    assertTrue(isSingleFileName("Tom – Oktober 2026.mp4"))
  }

  @Test
  fun separatorsAndDotNamesAreRefused() {
    for (name in listOf("", " ", ".", "..", "../db.sqlite", "a/b.mp4", "a\\b.mp4", "a\u0000.mp4")) {
      assertFalse(name, isSingleFileName(name))
    }
  }
}
