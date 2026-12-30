package dev.kidsdiary.app.render

/** One second of the month video, validated from the Dart `RenderSegment.toMap()` shape. */
data class RenderSegmentSpec(
  val path: String,
  val isImage: Boolean,
  val startMs: Long,
  val durationMs: Long,
  val crop: NdcCrop,
  val label: String,
) {

  companion object {
    private const val MIN_EDGE = 0.0
    private const val MAX_EDGE = 1.0

    // Dart computes left + width in doubles, so a crop flush with the edge may overshoot by ulps.
    private const val EDGE_TOLERANCE = 1e-9

    fun fromMap(map: Map<*, *>): RenderSegmentSpec {
      val startMs = ChannelArgs.number(map, "startMs").toLong()
      require(startMs >= 0) { "startMs must not be negative, was $startMs" }
      val durationMs = ChannelArgs.number(map, "durationMs").toLong()
      require(durationMs > 0) { "durationMs must be positive, was $durationMs" }
      val path = ChannelArgs.value<String>(map, "path")
      require(path.isNotBlank()) { "path must not be blank" }
      return RenderSegmentSpec(
        path = path,
        isImage = ChannelArgs.value<Boolean>(map, "isImage"),
        startMs = startMs,
        durationMs = durationMs,
        crop = parseCrop(ChannelArgs.value<Map<*, *>>(map, "crop")),
        label = ChannelArgs.value<String>(map, "label"),
      )
    }

    private fun parseCrop(map: Map<*, *>): NdcCrop {
      val left = ChannelArgs.number(map, "left").toDouble()
      val top = ChannelArgs.number(map, "top").toDouble()
      val width = ChannelArgs.number(map, "width").toDouble()
      val height = ChannelArgs.number(map, "height").toDouble()
      // Media3 rejects empty crops and anything outside the frame would show black bars.
      require(width > MIN_EDGE && height > MIN_EDGE) { "crop must have a positive size" }
      require(left >= MIN_EDGE && left + width <= MAX_EDGE + EDGE_TOLERANCE) {
        "crop exceeds the frame width"
      }
      require(top >= MIN_EDGE && top + height <= MAX_EDGE + EDGE_TOLERANCE) {
        "crop exceeds the frame height"
      }
      return NdcCrop.fromNormalized(left, top, width, height)
    }
  }
}
