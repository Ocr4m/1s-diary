package dev.kidsdiary.app.analysis

import java.io.IOException

/**
 * Seam between [AnalysisChannel] and the Android media implementation, so the channel is
 * JVM-testable. Every method may block for a long time and must run off the main thread.
 */
interface Analyzer {

  /** Display size, duration and per-quarter-second loudness scores of the video at [path]. */
  @Throws(IOException::class)
  fun analyzeVideo(path: String): VideoAnalysis

  /** Size of the image at [path] as it is displayed, i.e. with EXIF orientation applied. */
  @Throws(IOException::class)
  fun probeImage(path: String): ImageSize

  /** Duration, display size and audio presence of the video at [path]. */
  @Throws(IOException::class)
  fun probe(path: String): ProbeResult

  /** Writes [count] evenly spaced JPEG frames, [heightPx] high, to [outDir] in time order. */
  @Throws(IOException::class)
  fun filmstrip(path: String, count: Int, heightPx: Int, outDir: String): List<String>

  /**
   * Writes one JPEG frame of the video at [path], [heightPx] high, to [destPath]. A [atMs] past
   * the end is clamped to the duration.
   */
  @Throws(IOException::class)
  fun writeFrame(path: String, destPath: String, atMs: Long, heightPx: Int)

  /**
   * Capture time stored in the file itself as epoch milliseconds (EXIF for images, container date
   * for videos), or null when absent or unreadable. Only a missing file is an error.
   */
  @Throws(IOException::class)
  fun embeddedCaptureTime(path: String): Long?

  /** Free bytes on the volume holding the app's data directory. */
  fun freeBytes(): Long
}
