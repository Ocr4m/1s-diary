package dev.kidsdiary.app.share

import android.content.Intent

/**
 * The items an incoming intent shares: one for SEND, all in order for SEND_MULTIPLE, nothing for
 * any other action. Generic so the logic is testable on the JVM, where android.net.Uri cannot be
 * created; callers use it with Uri.
 */
internal fun <T> sharedUris(
  action: String?,
  single: T?,
  multiple: List<T>?,
): List<T> = when (action) {
  Intent.ACTION_SEND -> listOfNotNull(single)
  Intent.ACTION_SEND_MULTIPLE -> multiple.orEmpty()
  else -> emptyList()
}

/**
 * Whether onCreate should queue the intent's items. Not after a restore, and not when reopened
 * from Recents: Android then re-delivers the original SEND intent, whose items were imported
 * already and whose read grants have expired.
 */
internal fun shouldTakeShare(flags: Int, restored: Boolean): Boolean =
  !restored && (flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0
