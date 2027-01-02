package dev.kidsdiary.app.share

import dev.kidsdiary.app.render.ChannelArgs
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.Executor
import java.util.concurrent.RejectedExecutionException

/**
 * Bridges `MethodChannelShareSource` on the Dart side to a [ShareSource]. Calls arrive on the
 * main thread; describing and copying run on [worker] because Google Photos may download a cloud
 * item first (about 10 s), and every call is answered exactly once back on [mainThread].
 * Shared URIs wait in a queue until Dart takes them, since a share can arrive before Dart listens.
 */
class ShareChannel(
  messenger: BinaryMessenger,
  private val source: ShareSource,
  private val worker: Executor,
  private val mainThread: Executor,
) : MethodChannel.MethodCallHandler {

  private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
  private val pending = mutableListOf<String>()

  fun register() {
    methodChannel.setMethodCallHandler(this)
  }

  fun unregister() {
    methodChannel.setMethodCallHandler(null)
  }

  /** Main thread only, like every channel call. */
  fun addPending(uris: List<String>) {
    pending.addAll(uris)
  }

  fun notifyArrived() {
    methodChannel.invokeMethod(SHARE_ARRIVED_METHOD, null)
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    if (call.method == TAKE_PENDING_METHOD) {
      result.success(pending.toList())
      pending.clear()
      return
    }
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
      result.error(ERROR_SHARE_COPY_FAILED, "Sharing is shut down: ${e.message}", null)
    }
  }

  private fun runAndReply(method: String, task: () -> Any, result: MethodChannel.Result) {
    val reply: (MethodChannel.Result) -> Unit = try {
      val value = task()
      ({ it.success(value) })
    } catch (e: IOException) {
      // Android names the errno in the message: "write failed: ENOSPC (No space left on device)".
      val isFull = e.message?.contains(NO_SPACE_ERRNO) == true
      val code = if (isFull) ERROR_STORAGE_FULL else ERROR_SHARE_COPY_FAILED
      failure("$method failed: ${e.message}", code)
    } catch (e: RuntimeException) {
      // Boundary: a provider may throw SecurityException or the like; Dart still needs
      // exactly one answer instead of waiting forever.
      failure("$method crashed: ${e::class.java.simpleName}: ${e.message}")
    }
    mainThread.execute { reply(result) }
  }

  private fun failure(
    message: String,
    code: String = ERROR_SHARE_COPY_FAILED,
  ): (MethodChannel.Result) -> Unit = {
    it.error(code, message, null)
  }

  /** Parses the arguments up front so bad requests fail fast without touching the worker. */
  private fun taskFor(call: MethodCall): (() -> Any)? {
    val arguments = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
    return when (call.method) {
      DESCRIBE_METHOD -> {
        val uri = nonBlank(arguments, "uri")
        ({ source.describe(uri).toMap() })
      }
      COPY_METHOD -> {
        val uri = nonBlank(arguments, "uri")
        val destPath = nonBlank(arguments, "destPath")
        ({ source.copy(uri, destPath) })
      }
      else -> null
    }
  }

  private fun nonBlank(arguments: Map<*, *>, key: String): String {
    val value = ChannelArgs.value<String>(arguments, key)
    require(value.isNotBlank()) { "$key must not be blank" }
    return value
  }

  private companion object {
    const val METHOD_CHANNEL = "kidsdiary/share"
    const val TAKE_PENDING_METHOD = "takePending"
    const val DESCRIBE_METHOD = "describe"
    const val COPY_METHOD = "copy"
    const val SHARE_ARRIVED_METHOD = "shareArrived"
    const val ERROR_INVALID_REQUEST = "INVALID_REQUEST"
    const val ERROR_SHARE_COPY_FAILED = "SHARE_COPY_FAILED"
    const val ERROR_STORAGE_FULL = "STORAGE_FULL"
    const val NO_SPACE_ERRNO = "ENOSPC"
  }
}
