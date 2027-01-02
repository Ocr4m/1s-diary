package dev.kidsdiary.app.share

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.FileNotFoundException
import java.io.IOException
import java.nio.ByteBuffer
import java.util.concurrent.Executor
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ShareChannelTest {

  private val source = FakeShareSource()
  private val worker = QueuedExecutor()
  private val mainThread = QueuedExecutor()
  private val channel = ShareChannel(NoOpMessenger(), source, worker, mainThread)
  private val result = RecordingResult()

  @Test
  fun copyRunsOnWorkerAndRepliesBytes() {
    channel.onMethodCall(MethodCall("copy", mapOf("uri" to PHOTO, "destPath" to DEST)), result)
    assertTrue(result.replies.isEmpty())

    worker.runAll()
    assertTrue(result.replies.isEmpty())

    mainThread.runAll()
    assertEquals(listOf("success"), result.replies)
    assertEquals(BYTES, result.value)
    assertEquals(listOf("copy:$PHOTO:$DEST"), source.calls)
  }

  @Test
  fun describeRepliesNullDateWhenMissing() {
    source.info = SharedItemInfo("IMG_1.jpg", "image/jpeg", null, 1234L, null)

    call("describe", mapOf("uri" to PHOTO))

    assertEquals(
      mapOf(
        "displayName" to "IMG_1.jpg",
        "mimeType" to "image/jpeg",
        "dateTakenMs" to null,
        "sizeBytes" to 1234L,
        "authority" to null,
      ),
      result.value,
    )
  }

  @Test
  fun describeRepliesTheSharingAppsAuthority() {
    source.info = SharedItemInfo(
      "VID-20261021-WA0003.mp4",
      "video/mp4",
      null,
      1234L,
      "com.whatsapp.provider.media",
    )

    call("describe", mapOf("uri" to PHOTO))

    assertEquals("com.whatsapp.provider.media", (result.value as Map<*, *>)["authority"])
  }

  @Test
  fun copyFailureRepliesErrorWithMessage() {
    source.failure = FileNotFoundException("no space left")

    call("copy", mapOf("uri" to PHOTO, "destPath" to DEST))

    assertEquals(listOf("error:SHARE_COPY_FAILED"), result.replies)
    assertTrue(result.message!!.contains("no space left"))
  }

  @Test
  fun aFullDeviceRepliesItsOwnError() {
    source.failure = IOException("write failed: ENOSPC (No space left on device)")

    call("copy", mapOf("uri" to PHOTO, "destPath" to DEST))

    assertEquals(listOf("error:STORAGE_FULL"), result.replies)
  }

  @Test
  fun takePendingClearsTheQueue() {
    channel.addPending(listOf(PHOTO, VIDEO))

    call("takePending", null)
    assertEquals(listOf(PHOTO, VIDEO), result.value)

    val second = RecordingResult()
    channel.onMethodCall(MethodCall("takePending", null), second)
    assertEquals(emptyList<String>(), second.value)
  }

  @Test
  fun missingUriIsInvalidRequestWithoutTouchingTheSource() {
    call("copy", mapOf("destPath" to DEST))

    assertEquals(listOf("error:INVALID_REQUEST"), result.replies)
    assertTrue(source.calls.isEmpty())
  }

  @Test
  fun unknownMethodIsNotImplemented() {
    call("share", null)

    assertEquals(listOf("notImplemented"), result.replies)
  }

  private fun call(method: String, arguments: Map<String, Any>?) {
    channel.onMethodCall(MethodCall(method, arguments), result)
    worker.runAll()
    mainThread.runAll()
  }

  private class FakeShareSource : ShareSource {
    val calls = mutableListOf<String>()
    var failure: Exception? = null
    var info = SharedItemInfo("IMG_1.jpg", "image/jpeg", 1_700_000_000_000L, 10L, "media")

    override fun describe(uri: String): SharedItemInfo {
      record("describe:$uri")
      return info
    }

    override fun copy(uri: String, destPath: String): Long {
      record("copy:$uri:$destPath")
      return BYTES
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
      // Nothing listens in these tests.
    }

    override fun send(
      channel: String,
      message: ByteBuffer?,
      callback: BinaryMessenger.BinaryReply?,
    ) {
      // Nothing listens in these tests.
    }

    override fun setMessageHandler(
      channel: String,
      handler: BinaryMessenger.BinaryMessageHandler?,
    ) {
      // Handlers are not exercised; the tests call onMethodCall directly.
    }
  }

  private companion object {
    const val PHOTO = "content://photos/1"
    const val VIDEO = "content://photos/2"
    const val DEST = "/files/imports/1.jpg"
    const val BYTES = 4096L
  }
}
