package dev.kidsdiary.app.export

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Told by the share sheet when the parent picked an app; a sheet that closes without this call
 * was dismissed.
 */
class ShareTargetReceiver : BroadcastReceiver() {

  override fun onReceive(context: Context, intent: Intent) {
    targetChosen = true
  }

  companion object {
    @Volatile
    var targetChosen = false
  }
}
