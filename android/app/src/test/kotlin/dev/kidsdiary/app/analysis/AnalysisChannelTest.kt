package dev.kidsdiary.app.analysis

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.FileNotFoundException
import java.nio.ByteBuffer
import java.util.concurrent.Executor
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AnalysisChannelTest {

  private val analyzer = FakeAnalyzer()
  private val worker = QueuedExecutor()
  private val mainThread = QueuedExecutor()
  private val channel = AnalysisChannel(NoOpMessenger(), analyzer, worker, mainThread)
  private val result = RecordingResult()

  @Test
  fun analyzeVideoRunsOnWorkerAndRepliesOnMainThread() {
    channel.onMethodCall(MethodCall("analyzeVideo", mapOf("path" to CLIP)), result)
    assertTrue(result.replies.isEmpty())

    worker.runAll()
    assertTrue(result.replies.isEmpty())

    mainThread.runAll()
    assertEquals(listOf("success"), result.replies)
    val reply = result.value as Map<*, *>
    assertEquals(2000L, reply["durationMs"])
    assertEquals(1920, reply["displayWidth"])
    assertEquals(1080, reply["displayHeight"])
    assertArrayEquals(doubleArrayOf(0.25, 1.0), reply["scores"] as DoubleArray, 0.0)
    assertEquals(listOf("analyzeVideo:$CLIP"), analyzer.calls)
  }

  @Test
  fun probeRepliesWithStreamFacts() {
    call("probe", mapOf("path" to CLIP))

    assertEquals(
      mapOf("durationMs" to 3017L, "width" to 1080, "height" to 1920, "hasAudio" to true),
      result.value,
    )
  }

  @Test
  fun probeImageRepliesWithDisplaySize() {
    call("probeImage", mapOf("path" to STILL))

    assertEquals(mapOf("displayWidth" to 3000, "displayHeight" to 4000), result.value)
  }

  @Test
  fun filmstripPassesArgumentsAndRepliesWithPaths() {
    call("filmstrip", mapOf("path" to CLIP, "count" to 2, "heightPx" to 96, "outDir" to OUT_DIR))

    assertEquals(listOf("filmstrip:$CLIP:2:96:$OUT_DIR"), analyzer.calls)
    assertEquals(listOf("$OUT_DIR/frame_00.jpg", "$OUT_DIR/frame_01.jpg"), result.value)
  }

  @Test
  fun writeFramePassesArgumentsAndRepliesWithSuccess() {
    call(
      "writeFrame",
      mapOf("path" to CLIP, "destPath" to STILL, "atMs" to 1500, "heightPx" to 720),
    )

    assertEquals(listOf("writeFrame:$CLIP:$STILL:1500:720"), analyzer.calls)
    assertEquals(listOf("success"), result.replies)
  }

  @Test
  fun writeFrameWithNegativeTimeIsInvalidRequest() {
    call("writeFrame", mapOf("path" to CLIP, "destPath" to STILL, "atMs" to -1, "heightPx" to 720))

    assertEquals(listOf("error:INVALID_REQUEST"), result.replies)
    assertTrue(analyzer.calls.isEmpty())
  }

  @Test
  fun writeFrameHeightIsValidatedBeforeNarrowingToInt() {
    call(
      "writeFrame",
      mapOf("path" to CLIP, "destPath" to STILL, "atMs" to 0, "heightPx" to 4294967296L + 12),
    )

    assertEquals(listOf("error:INVALID_REQUEST"), result.replies)
    assertTrue(analyzer.calls.isEmpty())
  }

  @Test
  fun embeddedCaptureTimeRepliesNullWhenUnknown() {
    call("embeddedCaptureTime", mapOf("path" to CLIP))

    assertEquals(listOf("embeddedCaptureTime:$CLIP"), analyzer.calls)
    assertEquals(listOf("success"), result.replies)
    assertNull(result.value)
  }

  @Test
  fun embeddedCaptureTimeRepliesWithEpochMillis() {
    analyzer.embeddedTime = 1792475409000L

    call("embeddedCaptureTime", mapOf("path" to CLIP))

    assertEquals(1792475409000L, result.value)
  }

  @Test
  fun freeBytesNeedsNoArguments() {
    call("freeBytes", null)

    assertEquals(FREE_BYTES, result.value)
  }

  @Test
  fun ioFailureBecomesAnalysisFailed() {
    analyzer.failure = FileNotFoundException("$CLIP: open failed: ENOENT")

    call("analyzeVideo", mapOf("path" to CLIP))

    assertEquals(listOf("error:ANALYSIS_FAILED"), result.replies)
    assertTrue(result.message!!.contains("ENOENT"))
  }

  @Test
  fun unexpectedRuntimeExceptionRepliesOnce() {
    analyzer.failure = IllegalStateException("codec released")

    call("probe", mapOf("path" to CLIP))

    assertEquals(listOf("error:ANALYSIS_FAILED"), result.replies)
  }

  @Test
  fun missingPathIsInvalidRequestWithoutAnalyzing() {
    call("probe", emptyMap<String, Any>())

    assertEquals(listOf("error:INVALID_REQUEST"), result.replies)
    assertTrue(analyzer.calls.isEmpty())
  }

  @Test
  fun filmstripCountOutOfRangeIsInvalidRequest() {
    call("filmstrip", mapOf("path" to CLIP, "count" to 0, "heightPx" to 96, "outDir" to OUT_DIR))

    assertEquals(listOf("error:INVALID_REQUEST"), result.replies)
    assertTrue(analyzer.calls.isEmpty())
  }

  @Test
  fun filmstripCountIsValidatedBeforeNarrowingToInt() {
    // 2^32 + 12 would silently become 12 if narrowed before validation.
    val overflowingCount = (1L shl 32) + 12L

    call(
      "filmstrip",
      mapOf("path" to CLIP, "count" to overflowingCount, "heightPx" to 96, "outDir" to OUT_DIR),
    )

    assertEquals(listOf("error:INVALID_REQUEST"), result.replies)
    assertTrue(analyzer.calls.isEmpty())
  }

  @Test
  fun unknownMethodIsNotImplemented() {
    call("transcode", mapOf("path" to CLIP))

    assertEquals(listOf("notImplemented"), result.replies)
  }

  private fun call(method: String, arguments: Map<String, Any>?) {
    channel.onMethodCall(MethodCall(method, arguments), result)
    worker.runAll()
    mainThread.runAll()
  }

  private class FakeAnalyzer : Analyzer {
    val calls = mutableListOf<String>()
    var failure: Exception? = null
    var embeddedTime: Long? = null

    override fun analyzeVideo(path: String): VideoAnalysis {
      record("analyzeVideo:$path")
      return VideoAnalysis(2000L, 1920, 1080, doubleArrayOf(0.25, 1.0))
    }

    override fun probeImage(path: String): ImageSize {
      record("probeImage:$path")
      return ImageSize(3000, 4000)
    }

    override fun probe(path: String): ProbeResult {
      record("probe:$path")
      return ProbeResult(3017L, 1080, 1920, hasAudio = true)
    }

    override fun filmstrip(path: String, count: Int, heightPx: Int, outDir: String): List<String> {
      record("filmstrip:$path:$count:$heightPx:$outDir")
      return (0 until count).map { index -> "$outDir/frame_0$index.jpg" }
    }

    override fun writeFrame(path: String, destPath: String, atMs: Long, heightPx: Int) {
      record("writeFrame:$path:$destPath:$atMs:$heightPx")
    }

    override fun embeddedCaptureTime(path: String): Long? {
      record("embeddedCaptureTime:$path")
      return embeddedTime
    }

    override fun freeBytes(): Long {
      record("freeBytes")
      return FREE_BYTES
    }

    private fun record(call: String) {
      calls.add(call)
      failure?.let { throw it }
    }
  }

  /** Holds submitted tasks until the test runs them, to observe which thread replies. */
  private class QueuedExecutor : Executor {
    private val tasks = ArrayDeque<Runnable>()

    override fun execute(command: Runnable) {
      tasks.addLast(command)
    }

    fun runAll() {
      while (tasks.isNotEmpty()) {
        tasks.removeFirst().run()
      }
    }
  }

  private class RecordingResult : MethodChannel.Result {
    val replies = mutableListOf<String>()
    var value: Any? = null
    var message: String? = null

    override fun success(result: Any?) {
      replies.add("success")
      value = result
    }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
      replies.add("error:$errorCode")
      message = errorMessage
    }

    override fun notImplemented() {
      replies.add("notImplemented")
    }
  }

  private class NoOpMessenger : BinaryMessenger {
    override fun send(channel: String, message: ByteBuffer?) {
      // Channels are never used to send in these tests.
    }

    override fun send(
      channel: String,
      message: ByteBuffer?,
      callback: BinaryMessenger.BinaryReply?,
    ) {
      // Channels are never used to send in these tests.
    }

    override fun setMessageHandler(
      channel: String,
      handler: BinaryMessenger.BinaryMessageHandler?,
    ) {
      // Handlers are not exercised; the tests call onMethodCall directly.
    }
  }

  private companion object {
    const val CLIP = "/media/clip.mp4"
    const val STILL = "/media/still.jpg"
    const val OUT_DIR = "/cache/strip"
    const val FREE_BYTES = 5_000_000_000L
  }
}
