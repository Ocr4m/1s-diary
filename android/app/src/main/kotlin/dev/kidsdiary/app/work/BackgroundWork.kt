package dev.kidsdiary.app.work

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.util.Log
import dev.kidsdiary.app.MainActivity
import dev.kidsdiary.app.R

/**
 * Keeps a render or an import going while the parent uses other apps: [WorkForegroundService]
 * runs for as long as the job does, so Android neither freezes nor ends the app meanwhile (an app
 * busy with files while cached is killed when its freeze fails), and its notification shows the
 * progress. When the job ends while the app is out of sight, a second notification says how it
 * went. Dart reports the job through the app channel; one runs at a time. Main thread only.
 */
class BackgroundWork(private val context: Context) {

  private val notifications = context.getSystemService(NotificationManager::class.java)
  private var notice: WorkNotice? = null
  private var steps = ProgressSteps()
  private var serviceStarted = false
  private var appVisible = true

  fun started(kind: WorkKind, notice: WorkNotice) {
    if (this.notice != null) {
      // A job Dart never finished, e.g. after a hot restart: the new one takes its place.
      finished(succeeded = false)
    }
    this.notice = notice
    steps = ProgressSteps()
    createChannels(notice)
    notifications.cancel(RESULT_NOTIFICATION_ID)
    WorkForegroundService.notification = progressNotification(notice, 0)
    WorkForegroundService.type = foregroundServiceTypeFor(kind, Build.VERSION.SDK_INT)
    serviceStarted = try {
      context.startForegroundService(Intent(context, WorkForegroundService::class.java))
      true
    } catch (e: IllegalStateException) {
      // Starting from the background is refused; the job still runs while the app is open.
      Log.w(TAG, "The job runs without its foreground service", e)
      false
    }
  }

  fun progressed(progress: Double) {
    val notice = notice ?: return
    val percent = steps.next(progress) ?: return
    if (serviceStarted) {
      val notification = progressNotification(notice, percent)
      WorkForegroundService.notification = notification
      notifications.notify(PROGRESS_NOTIFICATION_ID, notification)
    }
  }

  fun finished(succeeded: Boolean) {
    val notice = notice ?: return
    this.notice = null
    if (serviceStarted) {
      serviceStarted = false
      context.stopService(Intent(context, WorkForegroundService::class.java))
    }
    if (!appVisible) {
      notifications.notify(RESULT_NOTIFICATION_ID, resultNotification(notice, succeeded))
    }
  }

  /** Called as the app comes into sight and leaves it; a result only shows while it's away. */
  fun setAppVisible(visible: Boolean) {
    appVisible = visible
    if (visible) {
      // The screen already shows how it went.
      notifications.cancel(RESULT_NOTIFICATION_ID)
    }
  }

  private fun createChannels(notice: WorkNotice) {
    // Creating an existing channel again only renames it, e.g. after a language change.
    notifications.createNotificationChannel(
      NotificationChannel(
        PROGRESS_CHANNEL_ID,
        notice.progressChannelName,
        NotificationManager.IMPORTANCE_LOW,
      ),
    )
    notifications.createNotificationChannel(
      NotificationChannel(
        RESULT_CHANNEL_ID,
        notice.resultChannelName,
        NotificationManager.IMPORTANCE_DEFAULT,
      ),
    )
  }

  private fun progressNotification(notice: WorkNotice, percent: Int): Notification {
    return Notification.Builder(context, PROGRESS_CHANNEL_ID)
      .setSmallIcon(R.drawable.ic_notification)
      .setContentTitle(notice.title)
      .setContentText(notice.progressText)
      .setProgress(MAX_PERCENT, percent, false)
      .setOngoing(true)
      .setOnlyAlertOnce(true)
      .setCategory(Notification.CATEGORY_PROGRESS)
      .setContentIntent(openApp())
      .setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
      .build()
  }

  private fun resultNotification(notice: WorkNotice, succeeded: Boolean): Notification {
    return Notification.Builder(context, RESULT_CHANNEL_ID)
      .setSmallIcon(R.drawable.ic_notification)
      .setContentTitle(if (succeeded) notice.doneTitle else notice.title)
      .setContentText(if (succeeded) notice.doneText else notice.failedText)
      .setStyle(Notification.BigTextStyle())
      .setAutoCancel(true)
      .setContentIntent(openApp())
      .build()
  }

  // Brings the running app forward on its screen instead of starting it afresh.
  private fun openApp(): PendingIntent {
    val intent = Intent(context, MainActivity::class.java)
      .setAction(Intent.ACTION_MAIN)
      .addCategory(Intent.CATEGORY_LAUNCHER)
    return PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE)
  }

  /** The engine went away mid-job, taking the job with it. */
  fun abandon() {
    finished(succeeded = false)
  }

  companion object {
    const val PROGRESS_NOTIFICATION_ID = 1
    private const val RESULT_NOTIFICATION_ID = 2
    private const val PROGRESS_CHANNEL_ID = "work_progress"
    private const val RESULT_CHANNEL_ID = "work_result"
    private const val MAX_PERCENT = 100
    private const val TAG = "BackgroundWork"
  }
}

/**
 * The foreground service type for [kind] on [sdkInt]. Android 15 added one for media processing,
 * which a render is; data sync covers imports and local file processing on every version.
 */
fun foregroundServiceTypeFor(kind: WorkKind, sdkInt: Int): Int {
  return if (kind == WorkKind.RENDER && sdkInt >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING
  } else {
    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
  }
}

/**
 * Turns 0..1 progress into whole percents, each reported once, so the notification updates only
 * when what it shows changes.
 */
class ProgressSteps {
  private var last = -1

  fun next(progress: Double): Int? {
    val percent = (progress.coerceIn(0.0, 1.0) * PERCENT).toInt()
    if (percent == last) {
      return null
    }
    last = percent
    return percent
  }

  private companion object {
    const val PERCENT = 100
  }
}
