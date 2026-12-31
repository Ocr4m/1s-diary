package dev.kidsdiary.app.render

import android.app.Notification
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Runs while a render does, started and stopped by [BackgroundRender]. The render itself runs in
 * the app's engine; this service only marks the app as busy, so Android neither freezes nor ends
 * it, and holds the CPU awake while the screen is off.
 */
class RenderForegroundService : Service() {

  private var wakeLock: PowerManager.WakeLock? = null

  override fun onBind(intent: Intent?): IBinder? = null

  override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
    val shown = notification
    if (shown == null) {
      // Restarted without a render to show: nothing to keep alive.
      stopSelf()
      return START_NOT_STICKY
    }
    startForeground(
      BackgroundRender.PROGRESS_NOTIFICATION_ID,
      shown,
      foregroundServiceTypeFor(Build.VERSION.SDK_INT),
    )
    if (wakeLock == null) {
      wakeLock = getSystemService(PowerManager::class.java)
        .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, WAKE_LOCK_TAG)
        .apply { acquire(WAKE_LOCK_TIMEOUT_MS) }
    }
    // A killed app takes its render with it; restarting the service would bring back nothing.
    return START_NOT_STICKY
  }

  override fun onTimeout(startId: Int, fgsType: Int) {
    // Android 15 limits these service types to six hours a day; a render never takes that long.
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
    /** The progress notification to show; set by [BackgroundRender] before it starts us. */
    @Volatile var notification: Notification? = null

    private const val WAKE_LOCK_TAG = "1sDiary:render"

    // A backstop in case the service is never stopped; a month renders in a few minutes.
    private const val WAKE_LOCK_TIMEOUT_MS = 60 * 60 * 1000L
  }
}
