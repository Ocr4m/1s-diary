package dev.kidsdiary.app.render

import android.content.Context
import android.graphics.Color
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.text.SpannableString
import android.text.Spanned
import android.text.TextPaint
import android.text.style.AbsoluteSizeSpan
import android.text.style.CharacterStyle
import android.text.style.ForegroundColorSpan
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.effect.Crop
import androidx.media3.effect.FrameDropEffect
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.effect.StaticOverlaySettings
import androidx.media3.effect.TextOverlay
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.EncoderUtil
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.InAppMp4Muxer
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import java.io.File

/**
 * Stitches the month's segments into one portrait MP4 with Media3 Transformer.
 *
 * Must be called on the main thread: Transformer is bound to the main looper and does the heavy
 * lifting on its own threads, reporting back here.
 */
class MonthRenderer(private val context: Context) : Renderer {

  private val mainHandler = Handler(Looper.getMainLooper())
  private var transformer: Transformer? = null
  private var progressPoller: Runnable? = null
  private var pendingFinish: ((String?) -> Unit)? = null
  private var pendingOutput: File? = null

  override fun render(
    spec: RenderRequestSpec,
    onProgress: (Double) -> Unit,
    onFinished: (String?) -> Unit,
  ) {
    check(pendingFinish == null) { "A render is already running" }
    pendingFinish = onFinished
    pendingOutput = File(spec.outputPath)
    val listener = object : Transformer.Listener {
      override fun onCompleted(composition: Composition, exportResult: ExportResult) {
        onProgress(COMPLETE_PROGRESS)
        finish(failure = null)
      }

      override fun onError(
        composition: Composition,
        exportResult: ExportResult,
        exportException: ExportException,
      ) {
        finish(failure = "${exportException.errorCodeName}: ${exportException.message}")
      }
    }
    try {
      val newTransformer = buildTransformer(listener, spec.creationTimeEpochMs)
      newTransformer.start(buildComposition(spec), spec.outputPath)
      transformer = newTransformer
      startPollingProgress(newTransformer, onProgress)
    } catch (e: RuntimeException) {
      // Boundary: Media3 may throw anything while building or starting; the caller still needs
      // exactly one answer and the renderer must be free for the next request.
      transformer?.cancel()
      finish(failure = "Cannot start render: ${e::class.java.simpleName}: ${e.message}")
    }
  }

  /** Stops a running render, e.g. when the Flutter engine goes away, and reports it as failed. */
  override fun cancel() {
    transformer?.cancel()
    finish(failure = "Render cancelled")
  }

  private fun finish(failure: String?) {
    progressPoller?.let { mainHandler.removeCallbacks(it) }
    progressPoller = null
    val wasExporting = transformer != null
    transformer = null
    if (failure != null && wasExporting) {
      // A truncated file must not be mistaken for a finished month later on.
      pendingOutput?.delete()
    }
    pendingOutput = null
    val callback = pendingFinish
    pendingFinish = null
    callback?.invoke(failure)
  }

  private fun startPollingProgress(transformer: Transformer, onProgress: (Double) -> Unit) {
    val progressHolder = ProgressHolder()
    val poller = object : Runnable {
      override fun run() {
        if (transformer.getProgress(progressHolder) == Transformer.PROGRESS_STATE_AVAILABLE) {
          onProgress(progressHolder.progress / PERCENT)
        }
        mainHandler.postDelayed(this, PROGRESS_INTERVAL_MS)
      }
    }
    progressPoller = poller
    mainHandler.postDelayed(poller, PROGRESS_INTERVAL_MS)
  }

  private fun buildTransformer(
    listener: Transformer.Listener,
    creationTimeEpochMs: Long,
  ): Transformer {
    val hevcSupported = EncoderUtil.getSupportedEncoders(MimeTypes.VIDEO_H265).isNotEmpty()
    val format = VideoFormat.forEncoders(hevcSupported)
    val videoSettings = VideoEncoderSettings.Builder().setBitrate(format.bitrate).build()
    // Fallback stays on as a second line of defence: an HEVC encoder that is listed but rejects
    // 1080x1920 should still let Media3 pick settings it can encode.
    val encoderFactory = DefaultEncoderFactory.Builder(context)
      .setRequestedVideoEncoderSettings(videoSettings)
      .setEnableFallback(true)
      .build()
    return Transformer.Builder(context)
      .setLooper(Looper.getMainLooper())
      .setVideoMimeType(format.mimeType)
      .setAudioMimeType(MimeTypes.AUDIO_AAC)
      .setEncoderFactory(encoderFactory)
      // The platform muxer cannot be told a creation time; Media3's own muxer can.
      .setMuxerFactory(InAppMp4Muxer.Factory(CreationTimeMetadataProvider(creationTimeEpochMs)))
      .addListener(listener)
      .build()
  }

  private fun buildComposition(spec: RenderRequestSpec): Composition {
    val items = spec.segments.map { segment -> buildItem(segment, spec) }
    // Forcing an audio track gives stills a silent track, so audio stays continuous.
    val sequence = EditedMediaItemSequence.withAudioAndVideoFrom(items)
    return Composition.Builder(sequence)
      .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL)
      .build()
  }

  private fun buildItem(segment: RenderSegmentSpec, spec: RenderRequestSpec): EditedMediaItem {
    val mediaItem = MediaItem.Builder().setUri(Uri.fromFile(File(segment.path)))
    if (segment.isImage) {
      mediaItem
        .setImageDurationMs(segment.durationMs)
        .setMimeType(imageMimeType(segment.path))
    } else {
      val clipping = MediaItem.ClippingConfiguration.Builder()
        .setStartPositionMs(segment.startMs)
        .setEndPositionMs(segment.startMs + segment.durationMs)
        .build()
      mediaItem.setClippingConfiguration(clipping)
    }
    val videoEffects = buildList<Effect> {
      // setFrameRate below only paces stills: a clip keeps its own frame rate, so a 60 fps
      // clip would make the month's video change rate mid-stream. Dropping frames before the
      // other effects also spares them half the work.
      if (!segment.isImage) {
        add(FrameDropEffect.createDefaultFrameDropEffect(spec.fps.toFloat()))
      }
      add(Crop(segment.crop.left, segment.crop.right, segment.crop.bottom, segment.crop.top))
      add(
        Presentation.createForWidthAndHeight(
          spec.width,
          spec.height,
          Presentation.LAYOUT_SCALE_TO_FIT,
        ),
      )
      add(dateOverlay(segment.label))
    }
    val effects = Effects(listOf(EdgeFadeAudioProcessor(fadeMs = FADE_MS)), videoEffects)
    // The frame rate a still is shown at; clips are capped by the FrameDropEffect above.
    return EditedMediaItem.Builder(mediaItem.build())
      .setFrameRate(spec.fps)
      .setEffects(effects)
      .build()
  }

  private fun dateOverlay(label: String): OverlayEffect {
    val text = SpannableString(label)
    val styles = listOf(
      ForegroundColorSpan(Color.WHITE),
      AbsoluteSizeSpan(LABEL_TEXT_SIZE_PX),
      LabelShadowSpan(),
    )
    for (style in styles) {
      text.setSpan(style, 0, label.length, Spanned.SPAN_INCLUSIVE_INCLUSIVE)
    }
    val bottomLeftInset = NDC_MIN + LABEL_INSET * NDC_SPAN
    val settings = StaticOverlaySettings.Builder()
      .setOverlayFrameAnchor(NDC_MIN, NDC_MIN)
      .setBackgroundFrameAnchor(bottomLeftInset, bottomLeftInset)
      .build()
    return OverlayEffect(listOf(TextOverlay.createStaticTextOverlay(text, settings)))
  }

  private fun imageMimeType(path: String): String {
    val extension = path.substringAfterLast('.', missingDelimiterValue = "").lowercase()
    // Stills are stored without a reliable extension; Google Photos serves them as JPEG.
    return IMAGE_MIME_TYPES[extension] ?: MimeTypes.IMAGE_JPEG
  }

  /** Dark drop shadow so the white label stays legible on bright footage. */
  private class LabelShadowSpan : CharacterStyle() {
    override fun updateDrawState(textPaint: TextPaint) {
      textPaint.setShadowLayer(SHADOW_RADIUS_PX, SHADOW_OFFSET_PX, SHADOW_OFFSET_PX, SHADOW_COLOR)
    }
  }

  private companion object {
    const val FADE_MS = 30
    const val PROGRESS_INTERVAL_MS = 250L
    const val PERCENT = 100.0
    const val COMPLETE_PROGRESS = 1.0
    const val LABEL_TEXT_SIZE_PX = 72
    const val LABEL_INSET = 0.04f
    const val NDC_MIN = -1f
    const val NDC_SPAN = 2f
    const val SHADOW_RADIUS_PX = 6f
    const val SHADOW_OFFSET_PX = 3f
    const val SHADOW_COLOR = 0xB0000000.toInt()
    val IMAGE_MIME_TYPES = mapOf(
      "jpg" to MimeTypes.IMAGE_JPEG,
      "jpeg" to MimeTypes.IMAGE_JPEG,
      "png" to MimeTypes.IMAGE_PNG,
      "webp" to MimeTypes.IMAGE_WEBP,
      "heic" to MimeTypes.IMAGE_HEIC,
      "heif" to MimeTypes.IMAGE_HEIF,
    )
  }
}
