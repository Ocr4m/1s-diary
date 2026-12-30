package dev.kidsdiary.app

/**
 * Combines everything that wants the screen kept on into the window's single keep-screen-on
 * flag. With one writer per flag, Dart releasing its hold (e.g. the render screen closing its
 * preview) would switch the screen off under a render that is still running, and vice versa.
 * [apply] hears only real changes. Main thread only.
 */
class ScreenOnHolds(private val apply: (Boolean) -> Unit) {

  companion object {
    /** The native renderer, for as long as a render runs. */
    const val RENDER = "native:render"

    /** Prefix of Dart's owner names, so a Dart owner can never collide with [RENDER]. */
    const val DART_PREFIX = "dart:"
  }

  // One entry per owner, not one flag for all of Dart: two Dart screens (the render preview and
  // the share-receive screen) must not release each other's hold.
  private val holders = mutableSetOf<String>()

  fun set(holder: String, on: Boolean) {
    val wasOn = holders.isNotEmpty()
    if (on) {
      holders.add(holder)
    } else {
      holders.remove(holder)
    }
    val isOn = holders.isNotEmpty()
    if (isOn != wasOn) {
      apply(isOn)
    }
  }
}
