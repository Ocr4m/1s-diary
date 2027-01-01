package dev.kidsdiary.app.export

import android.app.Activity
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ComponentName
import android.content.Intent
import android.system.ErrnoException
import android.system.Os
import androidx.core.content.FileProvider
import java.io.File
import java.io.IOException

/**
 * Opens Android's share sheet for a rendered month video, leaving Little Seconds out: it accepts shared
 * videos, so the sheet would offer it its own video. Answers "shared" once the parent picked an
 * app and "dismissed" when the sheet closed without one.
 */
class VideoShareOut(private val activity: Activity) {

  private var pending: ((Result<String>) -> Unit)? = null

  /**
   * Shares the file at [path] under [fileName]; [done] gets the outcome, or a failure when the
   * sheet couldn't open. Only one share runs at a time.
   */
  fun share(path: String, fileName: String, mimeType: String, done: (Result<String>) -> Unit) {
    if (pending != null) {
      done(Result.failure(IllegalStateException("A share sheet is already open")))
      return
    }
    if (!isSingleFileName(fileName)) {
      done(Result.failure(IllegalArgumentException("Not a single file name: $fileName")))
      return
    }
    try {
      val uri = FileProvider.getUriForFile(activity, authority(), shareCopyOf(File(path), fileName))
      val send = Intent(Intent.ACTION_SEND)
        .setType(mimeType)
        .putExtra(Intent.EXTRA_STREAM, uri)
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      // The grant reaches the picked app through the chooser only via the clip data.
      send.clipData = ClipData.newRawUri(fileName, uri)
      val chosen = PendingIntent.getBroadcast(
        activity,
        0,
        Intent(activity, ShareTargetReceiver::class.java),
        // Mutable: the sheet adds the picked app to it. Explicit, so nobody else can fill it.
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
      )
      val chooser = Intent.createChooser(send, null, chosen.intentSender)
        .putExtra(
          Intent.EXTRA_EXCLUDE_COMPONENTS,
          arrayOf(ComponentName(activity, activity.javaClass)),
        )
      ShareTargetReceiver.targetChosen = false
      pending = done
      @Suppress("DEPRECATION") // FlutterActivity has no activity-result registry.
      activity.startActivityForResult(chooser, REQUEST_CODE)
    } catch (error: IOException) {
      fail(done, error)
    } catch (error: IllegalArgumentException) {
      fail(done, error)
    } catch (error: ActivityNotFoundException) {
      fail(done, error)
    }
  }

  /** True when [requestCode] was this share sheet closing. */
  fun onActivityResult(requestCode: Int): Boolean {
    if (requestCode != REQUEST_CODE) {
      return false
    }
    val done = pending ?: return true
    pending = null
    done(Result.success(if (ShareTargetReceiver.targetChosen) SHARED else DISMISSED))
    return true
  }

  private fun fail(done: (Result<String>) -> Unit, error: Exception) {
    pending = null
    done(Result.failure(error))
  }

  /**
   * The video under [fileName] in the one folder the provider serves; the folder holds only the
   * latest share. A hard link costs no space or time; a copy is the fallback.
   */
  private fun shareCopyOf(video: File, fileName: String): File {
    if (!video.isFile) {
      throw IOException("No video at ${video.path}")
    }
    val folder = File(activity.cacheDir, SHARE_OUT_FOLDER)
    folder.deleteRecursively()
    if (!folder.mkdirs()) {
      throw IOException("Could not create ${folder.path}")
    }
    val copy = File(folder, fileName)
    try {
      Os.link(video.path, copy.path)
    } catch (error: ErrnoException) {
      video.copyTo(copy, overwrite = true)
    }
    return copy
  }

  private fun authority() = activity.packageName + AUTHORITY_SUFFIX

  companion object {
    const val SHARED = "shared"
    const val DISMISSED = "dismissed"

    // Must match the provider in AndroidManifest.xml and the folder in res/xml/share_out_paths.xml.
    private const val AUTHORITY_SUFFIX = ".shareout"
    private const val SHARE_OUT_FOLDER = "share-out"
    private const val REQUEST_CODE = 0x1D1A
  }
}
