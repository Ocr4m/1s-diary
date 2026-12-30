package dev.kidsdiary.app.render

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessingPipeline
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.AudioProcessor.AudioFormat
import androidx.media3.common.audio.AudioProcessor.StreamMetadata
import com.google.common.collect.ImmutableList
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.assertEquals
import org.junit.Test

class EdgeFadeAudioProcessorTest {

  @Test
  fun fadesInAndOutOverThirtyMilliseconds() {
    val output = process(constantInput(DURATION_MS), chunkCount = 1)

    assertEquals(FRAME_COUNT, output.size)
    assertEquals(0, output[0].toInt())
    assertEquals(HALF_LEVEL.toDouble(), output[frameAt(15)].toDouble(), HALF_LEVEL * TOLERANCE)
    assertEquals(LEVEL.toInt(), output[frameAt(50)].toInt())
    assertEquals(0, output.last().toInt())
  }

  @Test
  fun chunkedInputMatchesSingleBuffer() {
    val single = process(constantInput(DURATION_MS), chunkCount = 1)
    val chunked = process(constantInput(DURATION_MS), chunkCount = 7)

    assertEquals(single.toList(), chunked.toList())
  }

  @Test
  fun shortStreamStillStartsAndEndsSilent() {
    val output = process(constantInput(durationMs = 20), chunkCount = 1)

    assertEquals(frameAt(20), output.size)
    assertEquals(0, output[0].toInt())
    assertEquals(0, output.last().toInt())
  }

  @Test
  fun endOfStreamBeforeDrainKeepsEveryFrame() {
    for (chunkFrames in listOf(2048, 4096)) {
      val output = processEndOfStreamBeforeDrain(constantInput(DURATION_MS), chunkFrames)

      assertEquals("chunk $chunkFrames", FRAME_COUNT, output.size)
      assertEquals(0, output[0].toInt())
      assertEquals(HALF_LEVEL.toDouble(), output[frameAt(15)].toDouble(), HALF_LEVEL * TOLERANCE)
      assertEquals(LEVEL.toInt(), output[frameAt(50)].toInt())
      assertEquals(0, output.last().toInt())
    }
  }

  @Test
  fun pipelineWithPartialDrainKeepsEveryFrame() {
    for (chunkFrames in listOf(2048, 4096)) {
      val output = processThroughPipeline(constantInput(ONE_SECOND_MS), chunkFrames)

      assertEquals("chunk $chunkFrames", frameAt(ONE_SECOND_MS), output.size)
      assertEquals(0, output[0].toInt())
      assertEquals(LEVEL.toInt(), output[frameAt(500)].toInt())
      assertEquals(0, output.last().toInt())
    }
  }

  @Test
  fun stereoFramesShareOneGain() {
    val interleaved = ShortArray(FRAME_COUNT * STEREO) { index ->
      if (index % STEREO == 0) LEVEL else (-LEVEL).toShort()
    }

    val output = process(interleaved, chunkCount = 3, channelCount = STEREO)

    assertEquals(FRAME_COUNT * STEREO, output.size)
    assertEquals(0, output[0].toInt())
    assertEquals(0, output[1].toInt())
    val halfFrame = frameAt(15) * STEREO
    assertEquals(HALF_LEVEL.toDouble(), output[halfFrame].toDouble(), HALF_LEVEL * TOLERANCE)
    assertEquals(-HALF_LEVEL.toDouble(), output[halfFrame + 1].toDouble(), HALF_LEVEL * TOLERANCE)
    val fullFrame = frameAt(50) * STEREO
    assertEquals(LEVEL.toInt(), output[fullFrame].toInt())
    assertEquals(-LEVEL.toInt(), output[fullFrame + 1].toInt())
    assertEquals(0, output[output.size - 2].toInt())
    assertEquals(0, output.last().toInt())
  }

  private fun process(input: ShortArray, chunkCount: Int, channelCount: Int = 1): ShortArray {
    val processor = configuredProcessor(channelCount)
    val collected = mutableListOf<Short>()
    val chunkSize = (input.size + chunkCount - 1) / chunkCount
    for (start in input.indices step chunkSize) {
      val chunk = input.copyOfRange(start, minOf(input.size, start + chunkSize))
      processor.queueInput(toBuffer(chunk))
      drain(processor.output, collected)
    }
    processor.queueEndOfStream()
    while (!processor.isEnded) {
      drain(processor.output, collected)
    }
    return collected.toShortArray()
  }

  /** Queues end of stream while the last chunk's output is still unread, as the pipeline may. */
  private fun processEndOfStreamBeforeDrain(input: ShortArray, chunkFrames: Int): ShortArray {
    val processor = configuredProcessor(channelCount = 1)
    val collected = mutableListOf<Short>()
    for (start in input.indices step chunkFrames) {
      if (start > 0) {
        drain(processor.output, collected)
      }
      val chunk = input.copyOfRange(start, minOf(input.size, start + chunkFrames))
      processor.queueInput(toBuffer(chunk))
    }
    processor.queueEndOfStream()
    while (!processor.isEnded) {
      drain(processor.output, collected)
    }
    return collected.toShortArray()
  }

  /** Feeds Media3's real pipeline like AudioGraphInput, with a consumer that reads in bites. */
  private fun processThroughPipeline(input: ShortArray, chunkFrames: Int): ShortArray {
    val pipeline = AudioProcessingPipeline(
      ImmutableList.of<AudioProcessor>(EdgeFadeAudioProcessor(fadeMs = FADE_MS)),
    )
    pipeline.configure(AudioFormat(SAMPLE_RATE, 1, C.ENCODING_PCM_16BIT))
    pipeline.flush(StreamMetadata.DEFAULT)
    val source = toBuffer(input)
    var pending = AudioProcessor.EMPTY_BUFFER
    val collected = mutableListOf<Short>()
    var endQueued = false
    var iterations = 0
    while (!pipeline.isEnded) {
      check(iterations++ < MAX_PIPELINE_ITERATIONS) { "pipeline did not end" }
      if (!pending.hasRemaining() && source.hasRemaining()) {
        pending = source.slice().order(ByteOrder.nativeOrder())
        pending.limit(minOf(chunkFrames * Short.SIZE_BYTES, pending.remaining()))
        source.position(source.position() + pending.limit())
      }
      if (pending.hasRemaining()) {
        pipeline.queueInput(pending)
      } else if (!endQueued) {
        pipeline.queueEndOfStream()
        endQueued = true
      }
      drainPartially(pipeline.output, collected)
    }
    return collected.toShortArray()
  }

  private fun configuredProcessor(channelCount: Int): EdgeFadeAudioProcessor {
    val processor = EdgeFadeAudioProcessor(fadeMs = FADE_MS)
    processor.configure(AudioFormat(SAMPLE_RATE, channelCount, C.ENCODING_PCM_16BIT))
    processor.flush(StreamMetadata.DEFAULT)
    return processor
  }

  private fun drainPartially(buffer: ByteBuffer, into: MutableList<Short>) {
    val readable = minOf(buffer.remaining(), PARTIAL_DRAIN_BYTES)
    val shorts = buffer.slice().order(ByteOrder.nativeOrder()).asShortBuffer()
    repeat(readable / Short.SIZE_BYTES) {
      into.add(shorts.get())
    }
    buffer.position(buffer.position() + readable)
  }

  private fun constantInput(durationMs: Int): ShortArray {
    return ShortArray(frameAt(durationMs)) { LEVEL }
  }

  private fun toBuffer(samples: ShortArray): ByteBuffer {
    val buffer = ByteBuffer.allocateDirect(samples.size * Short.SIZE_BYTES)
      .order(ByteOrder.nativeOrder())
    buffer.asShortBuffer().put(samples)
    return buffer
  }

  private fun drain(buffer: ByteBuffer, into: MutableList<Short>) {
    val shorts = buffer.order(ByteOrder.nativeOrder()).asShortBuffer()
    while (shorts.hasRemaining()) {
      into.add(shorts.get())
    }
    buffer.position(buffer.limit())
  }

  private fun frameAt(ms: Int): Int = SAMPLE_RATE * ms / MS_PER_SECOND

  private companion object {
    const val SAMPLE_RATE = 48_000
    const val MS_PER_SECOND = 1000
    const val FADE_MS = 30
    const val DURATION_MS = 100
    const val ONE_SECOND_MS = 1000
    const val STEREO = 2
    const val PARTIAL_DRAIN_BYTES = 1000
    const val MAX_PIPELINE_ITERATIONS = 100_000
    const val LEVEL: Short = 10_000
    const val HALF_LEVEL = 5_000
    const val TOLERANCE = 0.05
    val FRAME_COUNT = SAMPLE_RATE * DURATION_MS / MS_PER_SECOND
  }
}
