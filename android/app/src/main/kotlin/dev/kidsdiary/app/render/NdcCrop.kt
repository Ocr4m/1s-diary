package dev.kidsdiary.app.render

/**
 * A crop window in normalized device coordinates as Media3's `Crop` expects them: both axes span
 * -1..1 and y points up, whereas the Dart side describes crops in 0..1 with y pointing down.
 */
data class NdcCrop(val left: Float, val right: Float, val bottom: Float, val top: Float) {

  companion object {
    private const val NDC_SPAN = 2.0

    fun fromNormalized(left: Double, top: Double, width: Double, height: Double): NdcCrop {
      return NdcCrop(
        left = toNdc(left),
        right = toNdc(left + width),
        bottom = -toNdc(top + height),
        top = -toNdc(top),
      )
    }

    private fun toNdc(normalized: Double): Float = (normalized * NDC_SPAN - 1.0).toFloat()
  }
}
