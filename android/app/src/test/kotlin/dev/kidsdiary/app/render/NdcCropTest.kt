package dev.kidsdiary.app.render

import org.junit.Assert.assertEquals
import org.junit.Test

class NdcCropTest {

  @Test
  fun fullRectMapsToWholeFrame() {
    val crop = NdcCrop.fromNormalized(left = 0.0, top = 0.0, width = 1.0, height = 1.0)

    assertEquals(NdcCrop(left = -1f, right = 1f, bottom = -1f, top = 1f), crop)
  }

  @Test
  fun landscapeCentreCropIsSymmetric() {
    val crop = NdcCrop.fromNormalized(
      left = 0.341796875,
      top = 0.0,
      width = 0.31640625,
      height = 1.0,
    )

    assertEquals(-0.31640625f, crop.left, EPSILON)
    assertEquals(0.31640625f, crop.right, EPSILON)
    assertEquals(-1f, crop.bottom, EPSILON)
    assertEquals(1f, crop.top, EPSILON)
  }

  @Test
  fun yAxisIsInvertedForTallSourceCrop() {
    val crop = NdcCrop.fromNormalized(left = 0.0, top = 0.25, width = 1.0, height = 0.25)

    assertEquals(0.5f, crop.top, EPSILON)
    assertEquals(0f, crop.bottom, EPSILON)
  }

  private companion object {
    const val EPSILON = 1e-6f
  }
}
