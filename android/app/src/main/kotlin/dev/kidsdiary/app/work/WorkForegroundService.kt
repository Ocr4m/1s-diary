package dev.kidsdiary.app.work

import android.app.Notification
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder
import android.os.PowerManager

/**
 * Runs while a render or an import does, started and stopped by [BackgroundWork]. The job itself
 * runs in the app's engine; this service only marks the app as busy, so Android neither freezes
 * nor ends it, and holds the CPU awake while the screen is off.
 */
class WorkForegroundService : Service() {

  private var wakeLock: PowerManager.WakeLock? = null

  override fun onBind(intent: Intent?): IBinder? = null

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    val shown = notification
    if (shown == null) {
      // Restarted without a job to show: nothing to keep alive.
      stopSelf()
      return START_NOT_STICKY
    }
    startForeground(BackgroundWork.PROGRESS_NOTIFICATION_ID, shown, type)
    if (wakeLock == null) {
      wakeLock = getSystemService(PowerManager::class.java)
        .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, WAKE_LOCK_TAG)
        .apply { acquire(WAKE_LOCK_TIMEOUT_MS) }
    }
    // A killed app takes its job with it; restarting the service would bring back nothing.
    return START_NOT_STICKY
  }

  override fun onTimeout(startId: Int, fgsType: Int) {
    // Android 15 limits these service types to six hours a day; no job takes that long.
    stopSelf()
  }

  override fun onDestroy() {
    wakeLock?.takeIf { it.isHeld }?.release()
    wakeLock = null
    notification = null
    stopForeground(STOP_FOREGROUND_REMOVE)
    super.onDestroy()
  }

  companion object {
    /** The progress notification and service type; set by [BackgroundWork] before it starts us. */
    @Volatile var notification: Notification? = null

    @Volatile var type: Int = ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC

    private const val WAKE_LOCK_TAG = "1sDiary:work"

    // A backstop in case the service is never stopped; a job takes a few minutes.
    private const val WAKE_LOCK_TIMEOUT_MS = 60 * 60 * 1000L
  }
}
