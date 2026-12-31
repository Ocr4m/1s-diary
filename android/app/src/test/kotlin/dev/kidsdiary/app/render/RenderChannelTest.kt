package dev.kidsdiary.app.render

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import org.junit.Assert.assertEquals
import org.junit.Test

class RenderChannelTest {

  @Test
  fun unexpectedRendererExceptionRepliesOnceAndFreesChannel() {
    val renderer = ScriptedRenderer(
      { _ -> throw UnsupportedOperationException("codec missing") },
      { onFinished -> onFinished(null) },
    )
    val channel = RenderChannel(NoOpMessenger(), renderer)
    val first = RecordingResult()
    val second = RecordingResult()

    channel.onMethodCall(renderCall(), first)
    channel.onMethodCall(renderCall(), second)

    assertEquals(listOf("error:RENDER_FAILED"), first.replies)
    assertEquals(listOf("success"), second.replies)
  }

  @Test
  fun rendererFailureRepliesOnce() {
    val renderer = ScriptedRenderer({ onFinished -> onFinished("ENCODING_FAILED: boom") })
    val result = RecordingResult()

    RenderChannel(NoOpMessenger(), renderer).onMethodCall(renderCall(), result)

    assertEquals(listOf("error:RENDER_FAILED"), result.replies)
  }

  @Test
  fun invalidRequestIsRejectedWithoutRendering() {
    val renderer = ScriptedRenderer()
    val result = RecordingResult()
    val channel = RenderChannel(NoOpMessenger(), renderer)

    channel.onMethodCall(MethodCall("render", emptyMap<String, Any>()), result)

    assertEquals(listOf("error:INVALID_REQUEST"), result.replies)
    assertEquals(0, renderer.calls)
  }

  @Test
  fun reportsRenderingWhileARenderRuns() {
    var finish: ((String?) -> Unit)? = null
    val renderer = ScriptedRenderer(
      { onFinished -> finish = onFinished },
      { onFinished -> onFinished("ENCODING_FAILED: boom") },
    )
    val states = mutableListOf<Boolean>()
    val channel = RenderChannel(NoOpMessenger(), renderer) { states.add(it) }

    channel.onMethodCall(renderCall(), RecordingResult())
    assertEquals(listOf(true), states)
    finish!!(null)
    channel.onMethodCall(renderCall(), RecordingResult())

    assertEquals(listOf(true, false, true, false), states)
  }

  @Test
  fun renderKeepsTheScreenOnUntilItEnds() {
    val renderer = HoldingRenderer()
    val states = mutableListOf<Boolean>()
    val channel = RenderChannel(NoOpMessenger(), renderer) { states.add(it) }

    channel.onMethodCall(renderCall(), RecordingResult())
    renderer.reportProgress(HALF_DONE)
    assertEquals(listOf(true), states)
    renderer.finish(null)
    assertEquals(listOf(true, false), states)

    channel.onMethodCall(renderCall(), RecordingResult())
    renderer.reportProgress(HALF_DONE)
    assertEquals(listOf(true, false, true), states)
    renderer.finish("ENCODING_FAILED: boom")
    assertEquals(listOf(true, false, true, false), states)

    channel.onMethodCall(renderCall(), RecordingResult())
    assertEquals(listOf(true, false, true, false, true), states)
    // The engine going away cancels the running render.
    channel.unregister()
    assertEquals(listOf(true, false, true, false, true, false), states)
  }

  @Test
  fun watcherHearsTheNoticeTheProgressAndTheOutcome() {
    val renderer = HoldingRenderer()
    val watcher = RecordingWatcher()
    val channel = RenderChannel(NoOpMessenger(), renderer, watcher = watcher)

    channel.onMethodCall(renderCall(notice = RenderNoticeTest.NOTICE_MAP), RecordingResult())
    renderer.reportProgress(HALF_DONE)
    renderer.finish(null)
    channel.onMethodCall(renderCall(notice = RenderNoticeTest.NOTICE_MAP), RecordingResult())
    renderer.finish("ENCODING_FAILED: boom")

    assertEquals(
      listOf(
        "started:Mia · October 2026",
        "progress:$HALF_DONE",
        "finished:true",
        "started:Mia · October 2026",
        "finished:false",
      ),
      watcher.events,
    )
  }

  @Test
  fun aRenderWithoutANoticeStillRendersAndIsWatched() {
    val renderer = HoldingRenderer()
    val watcher = RecordingWatcher()
    val result = RecordingResult()

    RenderChannel(NoOpMessenger(), renderer, watcher = watcher).onMethodCall(renderCall(), result)
    renderer.finish(null)

    assertEquals(listOf("success"), result.replies)
    assertEquals(listOf("started:null", "finished:true"), watcher.events)
  }

  @Test
  fun aMalformedNoticeIsRejectedWithoutRendering() {
    val renderer = ScriptedRenderer()
    val watcher = RecordingWatcher()
    val result = RecordingResult()

    RenderChannel(NoOpMessenger(), renderer, watcher = watcher)
      .onMethodCall(renderCall(notice = RenderNoticeTest.NOTICE_MAP - "title"), result)

    assertEquals(listOf("error:INVALID_REQUEST"), result.replies)
    assertEquals(0, renderer.calls)
    assertEquals(emptyList<String>(), watcher.events)
  }

  @Test
  fun rejectedRequestDoesNotReportRendering() {
    val states = mutableListOf<Boolean>()
    val channel = RenderChannel(NoOpMessenger(), ScriptedRenderer()) { states.add(it) }

    channel.onMethodCall(MethodCall("render", emptyMap<String, Any>()), RecordingResult())

    assertEquals(emptyList<Boolean>(), states)
  }

  private fun renderCall(notice: Map<String, Any>? = null): MethodCall {
    val segment = mapOf(
      "path" to "/media/clip.mp4",
      "isImage" to false,
      "startMs" to 0,
      "durationMs" to 1000,
      "crop" to mapOf("left" to 0.0, "top" to 0.0, "width" to 1.0, "height" to 1.0),
      "label" to "Sat, Oct 3, 2026",
    )
    val request = mapOf(
      "segments" to listOf(segment),
      "outputPath" to "/out/month.mp4",
      "creationTimeEpochMs" to 1_793_487_540_000L,
      "width" to 1080,
      "height" to 1920,
      "fps" to 30,
    )
    return MethodCall("render", if (notice == null) request else request + ("notice" to notice))
  }

  /** Records what a [RenderWatcher] hears, as short strings. */
  private class RecordingWatcher : RenderWatcher {
    val events = mutableListOf<String>()

    override fun started(notice: RenderNotice?) {
      events.add("started:${notice?.title}")
    }

    override fun progressed(progress: Double) {
      events.add("progress:$progress")
    }

    override fun finished(succeeded: Boolean) {
      events.add("finished:$succeeded")
    }
  }

  /** Runs one scripted behaviour per render call. */
  private class ScriptedRenderer(vararg val script: ((String?) -> Unit) -> Unit) : Renderer {
    var calls = 0

    override fun render(
      spec: RenderRequestSpec,
      onProgress: (Double) -> Unit,
      onFinished: (String?) -> Unit,
    ) {
      script[calls++](onFinished)
    }

    override fun cancel() {
      // Nothing is running in these tests.
    }
  }

  /** Keeps each render running until the test finishes or cancels it, like Media3 does. */
  private class HoldingRenderer : Renderer {
    private var onProgress: ((Double) -> Unit)? = null
    private var onFinished: ((String?) -> Unit)? = null

    override fun render(
      spec: RenderRequestSpec,
      onProgress: (Double) -> Unit,
      onFinished: (String?) -> Unit,
    ) {
      this.onProgress = onProgress
      this.onFinished = onFinished
    }

    override fun cancel() {
      finish("Render cancelled")
    }

    fun reportProgress(progress: Double) {
      onProgress?.invoke(progress)
    }

    fun finish(failure: String?) {
      val callback = onFinished
      onFinished = null
      onProgress = null
      callback?.invoke(failure)
    }
  }

  private class RecordingResult : MethodChannel.Result {
    val replies = mutableListOf<String>()

    override fun success(result: Any?) {
      replies.add("success")
    }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
      replies.add("error:$errorCode")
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
    const val HALF_DONE = 0.5
  }
}
