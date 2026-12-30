package dev.kidsdiary.app.analysis

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.ExifInterface
import android.media.MediaMetadataRetriever
import android.media.MediaMetadataRetriever.METADATA_KEY_DATE
import android.media.MediaMetadataRetriever.METADATA_KEY_DURATION
import android.media.MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO
import android.media.MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT
import android.media.MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION
import android.media.MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH
import android.os.StatFs
import android.util.Log
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.IOException
import java.util.TimeZone
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Android implementation of [Analyzer] on top of the platform media APIs. Blocking: call it from
 * a worker thread.
 */
class MediaAnalyzer(private val context: Context) : Analyzer {

  override fun analyzeVideo(path: String): VideoAnalysis {
    val probe = probe(path)
    val audio = audioOrSilence(path, ActivityScorer.sampleCount(probe.durationMs))
    return VideoAnalysis(probe.durationMs, probe.width, probe.height, ActivityScorer.score(audio))
  }

  override fun probeImage(path: String): ImageSize {
    requireFile(path)
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(path, bounds)
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
      throw IOException("Cannot read the image size of $path")
    }
    val orientation = ExifInterface(path).getAttributeInt(
      ExifInterface.TAG_ORIENTATION,
      ExifInterface.ORIENTATION_NORMAL,
    )
    return if (orientation in QUARTER_TURN_ORIENTATIONS) {
      ImageSize(bounds.outHeight, bounds.outWidth)
    } else {
      ImageSize(bounds.outWidth, bounds.outHeight)
    }
  }

  override fun probe(path: String): ProbeResult = withRetriever(path) { probe(it, path) }

  override fun filmstrip(path: String, count: Int, heightPx: Int, outDir: String): List<String> {
    val directory = File(outDir)
    if (!directory.isDirectory && !directory.mkdirs()) {
      throw IOException("Cannot create filmstrip directory $outDir")
    }
    // Frames of an earlier, longer strip must not be mistaken for part of this one.
    val staleFrames = directory.listFiles { file -> FILMSTRIP_NAME.matches(file.name) }
    deleteFrames(staleFrames.orEmpty().asList())
    val written = mutableListOf<File>()
    try {
      withRetriever(path) { retriever ->
        val probe = probe(retriever, path)
        val durationUs = probe.durationMs * MICROS_PER_MILLI
        for (index in 0 until count) {
          // Slice centres, so the first and last thumbnails are not the clip's edge frames.
          val timeUs = (2L * index + 1) * durationUs / (2L * count)
          val file = File(directory, FILMSTRIP_NAME_FORMAT.format(index))
          written.add(file)
          writeFrame(retriever, probe, path, timeUs, heightPx, file, FILMSTRIP_JPEG_QUALITY)
        }
      }
    } catch (e: IOException) {
      deleteFrames(written)
      throw e
    } catch (e: RuntimeException) {
      // Leaves no partial strip behind whatever the platform throws; the channel reports it.
      deleteFrames(written)
      throw e
    }
    return written.map { it.path }
  }

  override fun writeFrame(path: String, destPath: String, atMs: Long, heightPx: Int) {
    val file = File(destPath)
    try {
      withRetriever(path) { retriever ->
        val probe = probe(retriever, path)
        val timeUs = min(atMs, probe.durationMs) * MICROS_PER_MILLI
        writeFrame(retriever, probe, path, timeUs, heightPx, file, STILL_JPEG_QUALITY)
      }
    } catch (e: IOException) {
      // A half-written still would be taken for a real one.
      file.delete()
      throw e
    } catch (e: RuntimeException) {
      file.delete()
      throw e
    }
  }

  override fun embeddedCaptureTime(path: String): Long? {
    requireFile(path)
    return try {
      val exifTime = exifCaptureTime(path)
      when {
        exifTime != null -> exifTime
        // A JPEG or HEIF without a date has nothing more to give; anything else may be a video.
        IMAGE_EXTENSIONS.contains(File(path).extension.lowercase()) -> null
        else -> videoCaptureTime(path)
      }
    } catch (e: IOException) {
      Log.w(TAG, "No readable capture time in $path: ${e.message}")
      null
    } catch (e: RuntimeException) {
      // Metadata readers throw assorted runtime exceptions on odd files; a missing date is fine.
      Log.w(TAG, "No readable capture time in $path: ${e::class.java.simpleName}")
      null
    }
  }

  private fun exifCaptureTime(path: String): Long? {
    val exif = ExifInterface(path)
    return CaptureTimeParser.exif(
      exif.getAttribute(ExifInterface.TAG_DATETIME_ORIGINAL),
      exif.getAttribute(ExifInterface.TAG_OFFSET_TIME_ORIGINAL),
      TimeZone.getDefault().toZoneId(),
    )
  }

  private fun videoCaptureTime(path: String): Long? {
    return withRetriever(path) { CaptureTimeParser.video(it.extractMetadata(METADATA_KEY_DATE)) }
  }

  override fun freeBytes(): Long = StatFs(context.filesDir.path).availableBytes

  /**
   * Loudness per sample, or silence when the audio cannot be decoded or is missing: all-zero
   * scores make the Dart side fall back to the centred second, which beats failing the import.
   */
  private fun audioOrSilence(path: String, sampleCount: Int): DoubleArray {
    return try {
      AudioLoudness.bucketRms(path, sampleCount)
    } catch (e: IOException) {
      silence(path, sampleCount, e)
    } catch (e: IllegalStateException) {
      // MediaCodec.CodecException and other codec state failures.
      silence(path, sampleCount, e)
    } catch (e: IllegalArgumentException) {
      // Thrown for unknown MIME types or formats the decoder rejects.
      silence(path, sampleCount, e)
    }
  }

  private fun silence(path: String, sampleCount: Int, cause: Exception): DoubleArray {
    Log.w(TAG, "Audio of $path is unreadable, scoring it as silent: ${cause.message}", cause)
    return DoubleArray(sampleCount)
  }

  private fun probe(retriever: MediaMetadataRetriever, path: String): ProbeResult {
    val durationMs = retriever.extractMetadata(METADATA_KEY_DURATION)?.toLongOrNull()
      ?: throw IOException("$path has no duration")
    val storedWidth = retriever.extractMetadata(METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull()
    val storedHeight = retriever.extractMetadata(METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull()
    if (storedWidth == null || storedHeight == null || storedWidth <= 0 || storedHeight <= 0) {
      throw IOException("$path has no video track")
    }
    val rotation = retriever.extractMetadata(METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
    // Phones store portrait video as landscape plus a rotation matrix, and Media3 may do the
    // same for our own renders.
    val isQuarterTurn = rotation % HALF_TURN_DEGREES != 0
    return ProbeResult(
      durationMs = durationMs,
      width = if (isQuarterTurn) storedHeight else storedWidth,
      height = if (isQuarterTurn) storedWidth else storedHeight,
      hasAudio = retriever.extractMetadata(METADATA_KEY_HAS_AUDIO) == HAS_AUDIO,
    )
  }

  /** Scales the frame at [timeUs] to [heightPx] high, at the display aspect ratio, into [file]. */
  private fun writeFrame(
    retriever: MediaMetadataRetriever,
    probe: ProbeResult,
    path: String,
    timeUs: Long,
    heightPx: Int,
    file: File,
    quality: Int,
  ) {
    val widthPx = max(1, (heightPx.toDouble() * probe.width / probe.height).roundToInt())
    // Key frames are plenty for thumbnails and stills and avoid decoding up to each exact time.
    val frame = retriever.getScaledFrameAtTime(
      timeUs,
      MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
      widthPx,
      heightPx,
    ) ?: throw IOException("No frame at ${timeUs / MICROS_PER_MILLI} ms in $path")
    writeJpeg(frame, file, quality)
  }

  private fun writeJpeg(frame: Bitmap, file: File, quality: Int) {
    try {
      FileOutputStream(file).use { output ->
        if (!frame.compress(Bitmap.CompressFormat.JPEG, quality, output)) {
          throw IOException("Cannot encode frame ${file.path}")
        }
      }
    } finally {
      frame.recycle()
    }
  }

  private fun deleteFrames(frames: Iterable<File>) {
    for (frame in frames) {
      if (frame.exists() && !frame.delete()) {
        Log.w(TAG, "Cannot delete filmstrip frame ${frame.path}")
      }
    }
  }

  private fun <T> withRetriever(path: String, block: (MediaMetadataRetriever) -> T): T {
    requireFile(path)
    return MediaMetadataRetriever().use { retriever ->
      try {
        retriever.setDataSource(path)
      } catch (e: RuntimeException) {
        // The platform reports unreadable or unsupported containers as IllegalArgumentException
        // or a bare RuntimeException ("setDataSource failed").
        throw IOException("Cannot open $path as a video: ${e.message}", e)
      }
      block(retriever)
    }
  }

  private fun requireFile(path: String) {
    if (!File(path).isFile) {
      throw FileNotFoundException("$path does not exist")
    }
  }

  private companion object {
    const val TAG = "MediaAnalyzer"
    const val MICROS_PER_MILLI = 1000L
    const val HALF_TURN_DEGREES = 180
    const val HAS_AUDIO = "yes"
    const val FILMSTRIP_JPEG_QUALITY = 80
    const val STILL_JPEG_QUALITY = 90
    const val FILMSTRIP_NAME_FORMAT = "frame_%02d.jpg"
    val IMAGE_EXTENSIONS = setOf("jpg", "jpeg", "heic", "heif")
    val FILMSTRIP_NAME = Regex("frame_\\d{2}\\.jpg")

    val QUARTER_TURN_ORIENTATIONS = setOf(
      ExifInterface.ORIENTATION_ROTATE_90,
      ExifInterface.ORIENTATION_ROTATE_270,
      ExifInterface.ORIENTATION_TRANSPOSE,
      ExifInterface.ORIENTATION_TRANSVERSE,
    )
  }
}
