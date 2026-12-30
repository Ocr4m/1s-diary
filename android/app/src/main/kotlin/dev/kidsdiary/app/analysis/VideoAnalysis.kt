package dev.kidsdiary.app.analysis

/** What the import needs from a video: its displayed size, length and activity curve. */
class VideoAnalysis(
  val durationMs: Long,
  val displayWidth: Int,
  val displayHeight: Int,
  val scores: DoubleArray,
) {

  fun toMap(): Map<String, Any> = mapOf(
    "durationMs" to durationMs,
    "displayWidth" to displayWidth,
    "displayHeight" to displayHeight,
    "scores" to scores.copyOf(),
  )
}
