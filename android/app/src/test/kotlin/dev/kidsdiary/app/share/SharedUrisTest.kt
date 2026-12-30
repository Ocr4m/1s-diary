package dev.kidsdiary.app.share

import android.content.Intent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

// Strings stand in for Uri: android.net.Uri cannot be created in plain JVM unit tests.
class SharedUrisTest {

  @Test
  fun sendGivesItsOneUri() {
    assertEquals(listOf(FIRST), sharedUris(Intent.ACTION_SEND, FIRST, null))
  }

  @Test
  fun sendMultipleGivesAllInOrder() {
    assertEquals(
      listOf(SECOND, FIRST, THIRD),
      sharedUris(Intent.ACTION_SEND_MULTIPLE, null, listOf(SECOND, FIRST, THIRD)),
    )
  }

  @Test
  fun otherActionsGiveNothing() {
    assertEquals(emptyList<String>(), sharedUris(Intent.ACTION_MAIN, FIRST, listOf(SECOND)))
  }

  @Test
  fun sendWithoutStreamGivesNothing() {
    assertEquals(emptyList<String>(), sharedUris(Intent.ACTION_SEND, null, null))
    assertEquals(emptyList<String>(), sharedUris(Intent.ACTION_SEND_MULTIPLE, null, null))
  }

  @Test
  fun aFreshLaunchTakesTheShare() {
    assertTrue(shouldTakeShare(Intent.FLAG_ACTIVITY_NEW_TASK, restored = false))
  }

  @Test
  fun aRestoredActivityDoesNotTakeTheShareAgain() {
    assertFalse(shouldTakeShare(0, restored = true))
  }

  @Test
  fun aLaunchFromRecentsDoesNotTakeTheOriginalShareAgain() {
    val fromRecents = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY
    assertFalse(shouldTakeShare(fromRecents, restored = false))
  }

  private companion object {
    const val FIRST = "content://photos/1"
    const val SECOND = "content://photos/2"
    const val THIRD = "content://photos/3"
  }
}
