package dev.kidsdiary.app.analysis

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Decodes a clip's first audio track and measures its loudness per score sample. */
internal object AudioLoudness {

  private const val AUDIO_MIME_PREFIX = "audio/"

  /**
   * Root-mean-square amplitude (0..1) of the clip's audio in each of [bucketCount] score samples.
   * A clip without audio gives all zeros.
   */
  @Throws(IOException::class)
  fun bucketRms(path: String, bucketCount: Int): DoubleArray {
    val buckets = PcmBuckets(bucketCount)
    val extractor = MediaExtractor()
    try {
      extractor.setDataSource(path)
      val trackIndex = audioTrackIndex(extractor) ?: return DoubleArray(bucketCount)
      extractor.selectTrack(trackIndex)
      val inputFormat = extractor.getTrackFormat(trackIndex)
      val mime = inputFormat.getString(MediaFormat.KEY_MIME)
        ?: throw IOException("Audio track of $path has no MIME type")
      val codec = MediaCodec.createDecoderByType(mime)
      try {
        codec.configure(inputFormat, null, null, 0)
        codec.start()
        var layout = PcmLayout.from(inputFormat)
        val endUs = bucketCount * ActivityScorer.SAMPLE_US
        val onFormat = { format: MediaFormat -> layout = PcmLayout.from(format) }
        DecodeLoop.run(extractor, codec, onFormat) { index, info ->
          val output = codec.getOutputBuffer(index)
            ?: throw IOException("Audio decoder returned no output buffer")
          output.position(info.offset)
          output.limit(info.offset + info.size)
          addPcm(buckets, output.slice().order(ByteOrder.nativeOrder()), info, layout)
          info.presentationTimeUs < endUs
        }
      } finally {
        codec.release()
      }
    } finally {
      extractor.release()
    }
    return buckets.rms()
  }

  private fun audioTrackIndex(extractor: MediaExtractor): Int? {
    return (0 until extractor.trackCount).firstOrNull { index ->
      val mime = extractor.getTrackFormat(index).getString(MediaFormat.KEY_MIME)
      mime?.startsWith(AUDIO_MIME_PREFIX) == true
    }
  }

  private fun addPcm(
    buckets: PcmBuckets,
    pcm: ByteBuffer,
    info: MediaCodec.BufferInfo,
    layout: PcmLayout,
  ) {
    when (layout.encoding) {
      AudioFormat.ENCODING_PCM_16BIT -> buckets.addPcm16(
        pcm.asShortBuffer(),
        info.presentationTimeUs,
        layout.sampleRate,
        layout.channelCount,
      )
      AudioFormat.ENCODING_PCM_FLOAT -> buckets.addPcmFloat(
        pcm.asFloatBuffer(),
        info.presentationTimeUs,
        layout.sampleRate,
        layout.channelCount,
      )
      else -> throw IOException("Unsupported PCM encoding ${layout.encoding}")
    }
  }

  /** How decoded PCM is laid out; decoders announce it with the output format. */
  private class PcmLayout(val sampleRate: Int, val channelCount: Int, val encoding: Int) {

    companion object {
      fun from(format: MediaFormat): PcmLayout {
        val encoding = if (format.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
          format.getInteger(MediaFormat.KEY_PCM_ENCODING)
        } else {
          // Decoders emit 16-bit PCM unless they say otherwise.
          AudioFormat.ENCODING_PCM_16BIT
        }
        return PcmLayout(
          format.getInteger(MediaFormat.KEY_SAMPLE_RATE),
          format.getInteger(MediaFormat.KEY_CHANNEL_COUNT),
          encoding,
        )
      }
    }
  }
}
