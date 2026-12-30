package dev.kidsdiary.app.render

/** A whole month render, validated from the Dart `RenderRequest.toMap()` shape. */
data class RenderRequestSpec(
  val segments: List<RenderSegmentSpec>,
  val outputPath: String,
  /** UTC milliseconds since 1970, written into the MP4 as its creation time. */
  val creationTimeEpochMs: Long,
  val width: Int,
  val height: Int,
  val fps: Int,
) {

  companion object {
    fun fromMap(map: Map<*, *>): RenderRequestSpec {
      val segments = ChannelArgs.value<List<*>>(map, "segments").map { segment ->
        require(segment is Map<*, *>) { "segments must contain maps" }
        RenderSegmentSpec.fromMap(segment)
      }
      require(segments.isNotEmpty()) { "segments must not be empty" }
      val outputPath = ChannelArgs.value<String>(map, "outputPath")
      require(outputPath.isNotBlank()) { "outputPath must not be blank" }
      val creationTimeEpochMs = ChannelArgs.number(map, "creationTimeEpochMs").toLong()
      require(creationTimeEpochMs > 0) { "creationTimeEpochMs must be positive" }
      val width = ChannelArgs.number(map, "width").toInt()
      val height = ChannelArgs.number(map, "height").toInt()
      val fps = ChannelArgs.number(map, "fps").toInt()
      require(width > 0 && height > 0) { "width and height must be positive" }
      require(fps > 0) { "fps must be positive" }
      return RenderRequestSpec(segments, outputPath, creationTimeEpochMs, width, height, fps)
    }
  }
}
