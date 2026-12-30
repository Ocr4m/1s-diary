package dev.kidsdiary.app.analysis

/** Stream facts of a video; [width] and [height] are display dimensions (rotation applied). */
data class ProbeResult(
  val durationMs: Long,
  val width: Int,
  val height: Int,
  val hasAudio: Boolean,
) {

  fun toMap(): Map<String, Any> = mapOf(
    "durationMs" to durationMs,
    "width" to width,
    "height" to height,
    "hasAudio" to hasAudio,
  )
}
