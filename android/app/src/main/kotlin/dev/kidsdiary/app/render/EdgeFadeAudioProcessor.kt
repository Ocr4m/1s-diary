package dev.kidsdiary.app.render

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor.AudioFormat
import androidx.media3.common.audio.AudioProcessor.StreamMetadata
import androidx.media3.common.audio.AudioProcessor.UnhandledAudioFormatException
import androidx.media3.common.audio.BaseAudioProcessor
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Ramps each clip's audio linearly in and out over [fadeMs] so hard cuts between one-second
 * segments do not click.
 *
 * The stream length is not known up front, so the last [fadeMs] of input are held back and only
 * released, faded out, after end of stream. Transformer signals end of stream per media item.
 */
class EdgeFadeAudioProcessor(private val fadeMs: Int) : BaseAudioProcessor() {

  private var fadeFrames = 0
  private var bytesPerFrame = 0
  private var framesEmitted = 0L
  private var heldBack = ByteArray(0)
  private var heldBackSize = 0

  init {
    require(fadeMs >= 0) { "fadeMs must not be negative, was $fadeMs" }
  }

  override fun onConfigure(inputAudioFormat: AudioFormat): AudioFormat {
    if (inputAudioFormat.encoding != C.ENCODING_PCM_16BIT
      && inputAudioFormat.encoding != C.ENCODING_PCM_FLOAT
    ) {
      throw UnhandledAudioFormatException(inputAudioFormat)
    }
    return if (fadeMs == 0) AudioFormat.NOT_SET else inputAudioFormat
  }

  override fun onFlush(streamMetadata: StreamMetadata) {
    fadeFrames = (inputAudioFormat.sampleRate.toLong() * fadeMs / MS_PER_SECOND).toInt()
    bytesPerFrame = inputAudioFormat.bytesPerFrame
    heldBack = ByteArray(fadeFrames * bytesPerFrame)
    heldBackSize = 0
    framesEmitted = 0
  }

  override fun onReset() {
    heldBack = ByteArray(0)
    heldBackSize = 0
    framesEmitted = 0
  }

  override fun queueInput(inputBuffer: ByteBuffer) {
    // The pipeline also polls with empty buffers; those must not replace pending output.
    val inputSize = inputBuffer.remaining()
    if (inputSize == 0) {
      return
    }
    val combined = ByteArray(heldBackSize + inputSize)
    heldBack.copyInto(combined, endIndex = heldBackSize)
    inputBuffer.get(combined, heldBackSize, inputSize)
    val keepSize = min(combined.size, heldBack.size)
    val emitSize = combined.size - keepSize
    combined.copyInto(heldBack, startIndex = emitSize)
    heldBackSize = keepSize
    if (emitSize > 0) {
      emit(combined, emitSize, fadeOutFrames = 0)
    }
  }

  override fun getOutput(): ByteBuffer {
    // The pipeline may queue end of stream while earlier output is still unread, so the tail is
    // only written once that output is consumed (super.isEnded()), as TrimmingAudioProcessor does.
    if (super.isEnded() && heldBackSize > 0) {
      emit(heldBack, heldBackSize, fadeOutFrames = heldBackSize / bytesPerFrame)
      heldBackSize = 0
    }
    return super.getOutput()
  }

  override fun isEnded(): Boolean = super.isEnded() && heldBackSize == 0

  /** Writes the first [size] bytes of [source]; the final [fadeOutFrames] frames ramp to zero. */
  private fun emit(source: ByteArray, size: Int, fadeOutFrames: Int) {
    val input = ByteBuffer.wrap(source, 0, size).order(ByteOrder.nativeOrder())
    val output = replaceOutputBuffer(size)
    val frameCount = size / bytesPerFrame
    val samplesPerFrame = inputAudioFormat.channelCount
    for (frame in 0 until frameCount) {
      val gain = gainFor(framesEmitted + frame, frameCount - frame, fadeOutFrames)
      for (sample in 0 until samplesPerFrame) {
        copySample(input, output, gain)
      }
    }
    framesEmitted += frameCount
    output.flip()
  }

  private fun gainFor(absoluteFrame: Long, framesUntilEnd: Int, fadeOutFrames: Int): Float {
    val fadeIn = min(1f, absoluteFrame.toFloat() / fadeFrames)
    if (fadeOutFrames == 0) {
      return fadeIn
    }
    // framesUntilEnd counts the current frame, so the final frame lands exactly on zero.
    val fadeOut = (framesUntilEnd - 1).toFloat() / fadeFrames
    return min(fadeIn, fadeOut)
  }

  private fun copySample(input: ByteBuffer, output: ByteBuffer, gain: Float) {
    if (inputAudioFormat.encoding == C.ENCODING_PCM_FLOAT) {
      output.putFloat(input.getFloat() * gain)
    } else {
      output.putShort((input.getShort() * gain).roundToInt().toShort())
    }
  }

  private companion object {
    const val MS_PER_SECOND = 1000
  }
}
