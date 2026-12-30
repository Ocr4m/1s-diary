package dev.kidsdiary.app.analysis

import dev.kidsdiary.app.render.ChannelArgs
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.Executor
import java.util.concurrent.RejectedExecutionException

/**
 * Bridges `MethodChannelMediaAnalyzer` on the Dart side to an [Analyzer]. Calls arrive on the
 * main thread; the analysis runs on [worker] because decoding blocks for seconds, and every call
 * is answered exactly once back on [mainThread], as Flutter requires.
 */
class AnalysisChannel(
  messenger: BinaryMessenger,
  private val analyzer: Analyzer,
  private val worker: Executor,
  private val mainThread: Executor,
) : MethodChannel.MethodCallHandler {

  private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)

  fun register() {
    methodChannel.setMethodCallHandler(this)
  }

  fun unregister() {
    methodChannel.setMethodCallHandler(null)
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    val task = try {
      taskFor(call)
    } catch (e: IllegalArgumentException) {
      result.error(ERROR_INVALID_REQUEST, "Invalid ${call.method} request: ${e.message}", null)
      return
    }
    if (task == null) {
      result.notImplemented()
      return
    }
    try {
      worker.execute { runAndReply(call.method, task, result) }
    } catch (e: RejectedExecutionException) {
      result.error(ERROR_ANALYSIS_FAILED, "Analysis is shut down: ${e.message}", null)
    }
  }

  private fun runAndReply(method: String, task: () -> Any?, result: MethodChannel.Result) {
    val reply: (MethodChannel.Result) -> Unit = try {
      val value = task()
      ({ it.success(value) })
    } catch (e: IOException) {
      failure("$method failed: ${e.message}")
    } catch (e: RuntimeException) {
      // Boundary: MediaCodec and friends throw assorted runtime exceptions; Dart still needs
      // exactly one answer instead of waiting forever.
      failure("$method crashed: ${e::class.java.simpleName}: ${e.message}")
    }
    mainThread.execute { reply(result) }
  }

  private fun failure(message: String): (MethodChannel.Result) -> Unit = {
    it.error(ERROR_ANALYSIS_FAILED, message, null)
  }

  /** Parses the arguments up front so bad requests fail fast without touching the worker. */
  private fun taskFor(call: MethodCall): (() -> Any?)? {
    val arguments = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
    return when (call.method) {
      ANALYZE_VIDEO_METHOD -> {
        val path = path(arguments)
        ({ analyzer.analyzeVideo(path).toMap() })
      }
      PROBE_IMAGE_METHOD -> {
        val path = path(arguments)
        ({ analyzer.probeImage(path).toMap() })
      }
      PROBE_METHOD -> {
        val path = path(arguments)
        ({ analyzer.probe(path).toMap() })
      }
      EMBEDDED_CAPTURE_TIME_METHOD -> {
        val path = path(arguments)
        ({ analyzer.embeddedCaptureTime(path) })
      }
      WRITE_FRAME_METHOD -> writeFrameTask(arguments)
      FILMSTRIP_METHOD -> filmstripTask(arguments)
      FREE_BYTES_METHOD -> ({ analyzer.freeBytes() })
      else -> null
    }
  }

  private fun filmstripTask(arguments: Map<*, *>): () -> Any {
    val path = path(arguments)
    // Validated as Long first: narrowing 2^32 + 12 straight to Int would pass as 12.
    val count = ChannelArgs.number(arguments, "count").toLong()
    val heightPx = ChannelArgs.number(arguments, "heightPx").toLong()
    val outDir = ChannelArgs.value<String>(arguments, "outDir")
    require(count in 1..MAX_FILMSTRIP_FRAMES) { "count must be 1..$MAX_FILMSTRIP_FRAMES" }
    require(heightPx in 1..MAX_FILMSTRIP_HEIGHT_PX) {
      "heightPx must be 1..$MAX_FILMSTRIP_HEIGHT_PX"
    }
    require(outDir.isNotBlank()) { "outDir must not be blank" }
    return { analyzer.filmstrip(path, count.toInt(), heightPx.toInt(), outDir) }
  }

  private fun writeFrameTask(arguments: Map<*, *>): () -> Any {
    val path = path(arguments)
    val destPath = ChannelArgs.value<String>(arguments, "destPath")
    val atMs = ChannelArgs.number(arguments, "atMs").toLong()
    // Validated as Long first, like the filmstrip height.
    val heightPx = ChannelArgs.number(arguments, "heightPx").toLong()
    require(destPath.isNotBlank()) { "destPath must not be blank" }
    require(atMs >= 0) { "atMs must not be negative" }
    require(heightPx in 1..MAX_FRAME_HEIGHT_PX) { "heightPx must be 1..$MAX_FRAME_HEIGHT_PX" }
    return {
      analyzer.writeFrame(path, destPath, atMs, heightPx.toInt())
      // The channel replies with something non-null, which Dart's _invoke requires.
      true
    }
  }

  private fun path(arguments: Map<*, *>): String {
    val path = ChannelArgs.value<String>(arguments, "path")
    require(path.isNotBlank()) { "path must not be blank" }
    return path
  }

  private companion object {
    const val METHOD_CHANNEL = "kidsdiary/analysis"
    const val ANALYZE_VIDEO_METHOD = "analyzeVideo"
    const val PROBE_IMAGE_METHOD = "probeImage"
    const val PROBE_METHOD = "probe"
    const val EMBEDDED_CAPTURE_TIME_METHOD = "embeddedCaptureTime"
    const val WRITE_FRAME_METHOD = "writeFrame"
    const val FILMSTRIP_METHOD = "filmstrip"
    const val FREE_BYTES_METHOD = "freeBytes"
    const val ERROR_INVALID_REQUEST = "INVALID_REQUEST"
    const val ERROR_ANALYSIS_FAILED = "ANALYSIS_FAILED"

    // Bounds keep a malformed request from writing thousands of files or huge bitmaps.
    const val MAX_FILMSTRIP_FRAMES = 60L
    const val MAX_FILMSTRIP_HEIGHT_PX = 1080L
    const val MAX_FRAME_HEIGHT_PX = 2160L
  }
}
