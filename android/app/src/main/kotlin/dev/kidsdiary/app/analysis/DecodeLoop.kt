package dev.kidsdiary.app.analysis

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.IOException

/** Pumps one extractor track through a started decoder on the calling thread. */
internal object DecodeLoop {

  private const val OUTPUT_TIMEOUT_US = 10_000L

  // Every idle iteration waits OUTPUT_TIMEOUT_US, so this is about two seconds without any
  // progress. It bounds a stuck codec at any stage, so it cannot block the single worker forever.
  private const val MAX_IDLE_ITERATIONS = 200

  /**
   * Feeds the selected track of [extractor] to [codec] and hands every non-empty output buffer
   * to [onOutput], which returns false once it needs no more. The loop releases each buffer
   * afterwards. [onFormat] receives output format changes. Ends at end of stream.
   */
  @Throws(IOException::class)
  fun run(
    extractor: MediaExtractor,
    codec: MediaCodec,
    onFormat: (MediaFormat) -> Unit,
    onOutput: (index: Int, info: MediaCodec.BufferInfo) -> Boolean,
  ) {
    val info = MediaCodec.BufferInfo()
    var inputDone = false
    var idleIterations = 0
    while (idleIterations < MAX_IDLE_ITERATIONS) {
      // Fill every free input buffer, then drain every ready output, without blocking: handling
      // one buffer per iteration left the codec starved or stalled on full output queues.
      var progressed = false
      while (!inputDone) {
        val fed = feedInput(extractor, codec)
        if (fed == Feed.NONE) {
          break
        }
        progressed = true
        inputDone = fed == Feed.END_OF_STREAM
      }
      var timeoutUs = if (progressed) 0L else OUTPUT_TIMEOUT_US
      while (true) {
        val outputIndex = codec.dequeueOutputBuffer(info, timeoutUs)
        timeoutUs = 0L
        if (outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
          onFormat(codec.outputFormat)
        } else if (outputIndex >= 0) {
          if (!handleOutput(codec, outputIndex, info, onOutput)) {
            return
          }
        } else if (outputIndex == MediaCodec.INFO_TRY_AGAIN_LATER) {
          break
        }
        progressed = true
      }
      idleIterations = if (progressed) 0 else idleIterations + 1
    }
    throw IOException("Decoder made no progress for $MAX_IDLE_ITERATIONS polls")
  }

  /** Passes one output buffer on and releases it; false once decoding should stop. */
  private fun handleOutput(
    codec: MediaCodec,
    index: Int,
    info: MediaCodec.BufferInfo,
    onOutput: (index: Int, info: MediaCodec.BufferInfo) -> Boolean,
  ): Boolean {
    val wantsMore = try {
      info.size <= 0 || onOutput(index, info)
    } finally {
      codec.releaseOutputBuffer(index, false)
    }
    return wantsMore && info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM == 0
  }

  private fun feedInput(extractor: MediaExtractor, codec: MediaCodec): Feed {
    val inputIndex = codec.dequeueInputBuffer(0L)
    if (inputIndex < 0) {
      return Feed.NONE
    }
    val buffer = codec.getInputBuffer(inputIndex)
      ?: throw IOException("Decoder returned no input buffer")
    val size = extractor.readSampleData(buffer, 0)
    if (size < 0) {
      codec.queueInputBuffer(inputIndex, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
      return Feed.END_OF_STREAM
    }
    codec.queueInputBuffer(inputIndex, 0, size, extractor.sampleTime, 0)
    extractor.advance()
    return Feed.SAMPLE
  }

  private enum class Feed { NONE, SAMPLE, END_OF_STREAM }
}
