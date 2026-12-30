package dev.kidsdiary.app

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WebLinksTest {

  @Test
  fun anHttpsPageIsOpened() {
    assertTrue(isWebLink("https://example.org/1s-diary/privacy"))
  }

  @Test
  fun otherSchemesAreRefused() {
    assertFalse(isWebLink("http://example.org/privacy"))
    assertFalse(isWebLink("file:///data/data/dev.kidsdiary.app/databases/kids_diary.sqlite"))
    assertFalse(isWebLink("content://media/external/images/1"))
    assertFalse(isWebLink("intent://scan/#Intent;scheme=zxing;end"))
    assertFalse(isWebLink("javascript:alert(1)"))
  }

  @Test
  fun malformedOrHostlessLinksAreRefused() {
    assertFalse(isWebLink(""))
    assertFalse(isWebLink("https://"))
    assertFalse(isWebLink("https:///privacy"))
    assertFalse(isWebLink("https://exa mple.org"))
  }
}
