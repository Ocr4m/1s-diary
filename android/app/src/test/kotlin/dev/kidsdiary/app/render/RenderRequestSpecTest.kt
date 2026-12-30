package dev.kidsdiary.app.render

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class RenderRequestSpecTest {

  @Test
  fun parsesChannelMap() {
    val spec = RenderRequestSpec.fromMap(requestMap(segmentMap()))

    assertEquals("/out/month.mp4", spec.outputPath)
    assertEquals(CREATION_TIME_MS, spec.creationTimeEpochMs)
    assertEquals(1080, spec.width)
    assertEquals(1920, spec.height)
    assertEquals(30, spec.fps)
    val segment = spec.segments.single()
    assertEquals("/media/clip.mp4", segment.path)
    assertEquals(false, segment.isImage)
    assertEquals(1500L, segment.startMs)
    assertEquals(1000L, segment.durationMs)
    assertEquals(NdcCrop(left = -1f, right = 1f, bottom = -1f, top = 1f), segment.crop)
    assertEquals("Sat, Oct 3, 2026", segment.label)
  }

  @Test
  fun acceptsLongNumbersFromChannel() {
    val segment = segmentMap() + mapOf("startMs" to 1500L, "durationMs" to 1000L)

    val spec = RenderRequestSpec.fromMap(requestMap(segment))

    assertEquals(1500L, spec.segments.single().startMs)
  }

  @Test
  fun acceptsCreationTimeSentAsInt() {
    val request = requestMap(segmentMap()) + mapOf("creationTimeEpochMs" to 1000)

    val spec = RenderRequestSpec.fromMap(request)

    assertEquals(1000L, spec.creationTimeEpochMs)
  }

  @Test
  fun rejectsMissingCreationTime() {
    val request = requestMap(segmentMap()) - "creationTimeEpochMs"

    val error = assertThrows(IllegalArgumentException::class.java) {
      RenderRequestSpec.fromMap(request)
    }

    assertTrue(error.message!!.contains("creationTimeEpochMs"))
  }

  @Test
  fun rejectsNonPositiveCreationTime() {
    val request = requestMap(segmentMap()) + mapOf("creationTimeEpochMs" to 0L)

    val error = assertThrows(IllegalArgumentException::class.java) {
      RenderRequestSpec.fromMap(request)
    }

    assertTrue(error.message!!.contains("creationTimeEpochMs"))
  }

  @Test
  fun rejectsEmptySegmentList() {
    val error = assertThrows(IllegalArgumentException::class.java) {
      RenderRequestSpec.fromMap(requestMap())
    }

    assertTrue(error.message!!.contains("segments"))
  }

  @Test
  fun rejectsNonPositiveDuration() {
    val segment = segmentMap() + mapOf("durationMs" to 0)

    val error = assertThrows(IllegalArgumentException::class.java) {
      RenderRequestSpec.fromMap(requestMap(segment))
    }

    assertTrue(error.message!!.contains("durationMs"))
  }

  @Test
  fun rejectsCropOutsideFrame() {
    val crop = mapOf("left" to 0.5, "top" to 0.0, "width" to 0.6, "height" to 1.0)
    val segment = segmentMap() + mapOf("crop" to crop)

    val error = assertThrows(IllegalArgumentException::class.java) {
      RenderRequestSpec.fromMap(requestMap(segment))
    }

    assertTrue(error.message!!.contains("crop"))
  }

  @Test
  fun rejectsMissingPath() {
    val segment = segmentMap() - "path"

    val error = assertThrows(IllegalArgumentException::class.java) {
      RenderRequestSpec.fromMap(requestMap(segment))
    }

    assertTrue(error.message!!.contains("path"))
  }

  private fun segmentMap(): Map<String, Any> {
    return mapOf(
      "path" to "/media/clip.mp4",
      "isImage" to false,
      "startMs" to 1500,
      "durationMs" to 1000,
      "crop" to mapOf("left" to 0.0, "top" to 0.0, "width" to 1.0, "height" to 1.0),
      "label" to "Sat, Oct 3, 2026",
    )
  }

  private fun requestMap(vararg segments: Map<String, Any>): Map<String, Any> {
    return mapOf(
      "segments" to segments.toList(),
      "outputPath" to "/out/month.mp4",
      "creationTimeEpochMs" to CREATION_TIME_MS,
      "width" to 1080,
      "height" to 1920,
      "fps" to 30,
    )
  }

  private companion object {
    // 2026-10-31T22:59:00Z: past Int range, as the channel delivers it.
    const val CREATION_TIME_MS = 1_793_487_540_000L
  }
}
