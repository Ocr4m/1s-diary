package dev.kidsdiary.app.render

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Bridges `MethodChannelRenderService` on the Dart side to a [Renderer]. All callbacks arrive
 * on the main thread, which is also where the renderer reports back. [onRenderingChanged] hears
 * when a render starts and ends, e.g. to keep the screen on meanwhile.
 */
class RenderChannel(
  messenger: BinaryMessenger,
  private val renderer: Renderer,
  private val onRenderingChanged: (Boolean) -> Unit = {},
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

  private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
  private val progressChannel = EventChannel(messenger, PROGRESS_CHANNEL)
  private var progressSink: EventChannel.EventSink? = null
  private var isRendering = false

  fun register() {
    methodChannel.setMethodCallHandler(this)
    progressChannel.setStreamHandler(this)
  }

  fun unregister() {
    methodChannel.setMethodCallHandler(null)
    progressChannel.setStreamHandler(null)
    progressSink = null
    renderer.cancel()
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    if (call.method != RENDER_METHOD) {
      result.notImplemented()
      return
    }
    if (isRendering) {
      result.error(ERROR_BUSY, "A render is already running", null)
      return
    }
    val spec = try {
      val arguments = call.arguments as? Map<*, *>
        ?: throw IllegalArgumentException("render expects a map argument")
      RenderRequestSpec.fromMap(arguments)
    } catch (e: IllegalArgumentException) {
      result.error(ERROR_INVALID_REQUEST, "Invalid render request: ${e.message}", null)
      return
    }
    isRendering = true
    onRenderingChanged(true)
    var replied = false
    val reply = { failure: String? ->
      // Guards the exactly-once reply even if the renderer reports and then throws.
      if (!replied) {
        replied = true
        isRendering = false
        onRenderingChanged(false)
        if (failure == null) {
          result.success(null)
        } else {
          result.error(ERROR_RENDER_FAILED, failure, null)
        }
      }
    }
    try {
      renderer.render(
        spec,
        onProgress = { progress -> progressSink?.success(progress) },
        onFinished = reply,
      )
    } catch (e: RuntimeException) {
      // Boundary: an escaped exception would leave Dart waiting and the channel stuck on BUSY.
      reply("Render crashed: ${e::class.java.simpleName}: ${e.message}")
    }
  }

  override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
    progressSink = events
  }

  override fun onCancel(arguments: Any?) {
    progressSink = null
  }

  private companion object {
    const val METHOD_CHANNEL = "kidsdiary/render"
    const val PROGRESS_CHANNEL = "kidsdiary/render/progress"
    const val RENDER_METHOD = "render"
    const val ERROR_BUSY = "BUSY"
    const val ERROR_INVALID_REQUEST = "INVALID_REQUEST"
    const val ERROR_RENDER_FAILED = "RENDER_FAILED"
  }
}
