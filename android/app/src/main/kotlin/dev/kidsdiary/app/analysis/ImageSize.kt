package dev.kidsdiary.app.analysis

/** Size of an image as it is displayed, after EXIF orientation. */
data class ImageSize(val displayWidth: Int, val displayHeight: Int) {

  fun toMap(): Map<String, Any> = mapOf(
    "displayWidth" to displayWidth,
    "displayHeight" to displayHeight,
  )
}
