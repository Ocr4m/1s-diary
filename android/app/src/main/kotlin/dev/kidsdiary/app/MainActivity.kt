package dev.kidsdiary.app

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import dev.kidsdiary.app.analysis.AnalysisChannel
import dev.kidsdiary.app.analysis.MediaAnalyzer
import dev.kidsdiary.app.export.VideoShareOut
import dev.kidsdiary.app.render.MonthRenderer
import dev.kidsdiary.app.render.RenderChannel
import dev.kidsdiary.app.share.ContentResolverShareSource
import dev.kidsdiary.app.share.ShareChannel
import dev.kidsdiary.app.share.sharedUris
import dev.kidsdiary.app.share.shouldTakeShare
import dev.kidsdiary.app.work.BackgroundWork
import dev.kidsdiary.app.work.WorkKind
import dev.kidsdiary.app.work.WorkNotice
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

  private var renderChannel: RenderChannel? = null
  private var analysisChannel: AnalysisChannel? = null
  private var shareChannel: ShareChannel? = null
  private var appChannel: MethodChannel? = null
  private val screenOnHolds = ScreenOnHolds(::keepScreenOn)
  private val videoShareOut = VideoShareOut(this)
  private val backgroundWork by lazy { BackgroundWork(applicationContext) }

  // Answers Dart's request to show notifications once Android's permission dialog closes.
  private var notificationPermissionResult: MethodChannel.Result? = null

  // One worker keeps at most one decoder busy with analysis, leaving codecs for playback.
  private var analysisWorker: ExecutorService? = null

  // Separate from analysis: a share copy can wait ~10 s on Google Photos and must not stall it.
  private var shareWorker: ExecutorService? = null

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val messenger = flutterEngine.dartExecutor.binaryMessenger
    renderChannel = RenderChannel(messenger, MonthRenderer(applicationContext)) { rendering ->
      screenOnHolds.set(ScreenOnHolds.RENDER, rendering)
    }.also { it.register() }
    val worker = Executors.newSingleThreadExecutor()
    analysisWorker = worker
    analysisChannel = AnalysisChannel(
      messenger,
      MediaAnalyzer(applicationContext),
      worker,
      applicationContext.mainExecutor,
    ).also { it.register() }
    val shareExecutor = Executors.newSingleThreadExecutor()
    shareWorker = shareExecutor
    shareChannel = ShareChannel(
      messenger,
      ContentResolverShareSource(applicationContext.contentResolver),
      shareExecutor,
      applicationContext.mainExecutor,
    ).also { it.register() }
    appChannel = MethodChannel(messenger, APP_CHANNEL).also { channel ->
      channel.setMethodCallHandler { call, result ->
        when (call.method) {
          "openGooglePhotos" -> result.success(openGooglePhotos())
          "sendEmail" -> {
            val to = call.argument<String>("to")
            val subject = call.argument<String>("subject")
            val body = call.argument<String>("body")
            if (to == null || subject == null || body == null) {
              result.error("BAD_ARGUMENT", "sendEmail needs to, subject and body", null)
            } else {
              result.success(sendEmail(to, subject, body))
            }
          }
          "deviceDetails" -> result.success(
            mapOf(
              "manufacturer" to Build.MANUFACTURER,
              "model" to Build.MODEL,
              "release" to Build.VERSION.RELEASE,
              "sdk" to Build.VERSION.SDK_INT,
            ),
          )
          "openUrl" -> {
            val url = call.argument<String>("url")
            if (url == null) {
              result.error("BAD_ARGUMENT", "openUrl needs url", null)
            } else {
              result.success(openUrl(url))
            }
          }
          "shareVideo" -> {
            val path = call.argument<String>("path")
            val fileName = call.argument<String>("fileName")
            val mimeType = call.argument<String>("mimeType")
            if (path == null || fileName == null || mimeType == null) {
              result.error("BAD_ARGUMENT", "shareVideo needs path, fileName and mimeType", null)
            } else {
              videoShareOut.share(path, fileName, mimeType) { outcome ->
                outcome.fold(
                  onSuccess = { result.success(it) },
                  onFailure = { result.error("SHARE_FAILED", it.message, null) },
                )
              }
            }
          }
          "setKeepScreenOn" -> {
            val on = call.argument<Boolean>("on")
            val owner = call.argument<String>("owner")
            if (on == null || owner.isNullOrEmpty()) {
              result.error("BAD_ARGUMENT", "setKeepScreenOn needs on and owner", null)
            } else {
              screenOnHolds.set(ScreenOnHolds.DART_PREFIX + owner, on)
              result.success(null)
            }
          }
          "requestNotificationPermission" -> requestNotificationPermission(result)
          "startBackgroundWork" -> {
            val arguments = call.arguments as? Map<*, *>
            try {
              val kind = WorkKind.fromName(arguments?.get("kind") as? String ?: "")
              val notice = arguments?.get("notice") as? Map<*, *>
                ?: throw IllegalArgumentException("notice is missing")
              backgroundWork.started(kind, WorkNotice.fromMap(notice))
              result.success(null)
            } catch (e: IllegalArgumentException) {
              result.error("BAD_ARGUMENT", "startBackgroundWork: ${e.message}", null)
            }
          }
          "reportBackgroundProgress" -> {
            val progress = call.argument<Double>("progress")
            if (progress == null) {
              result.error("BAD_ARGUMENT", "reportBackgroundProgress needs progress", null)
            } else {
              backgroundWork.progressed(progress)
              result.success(null)
            }
          }
          "finishBackgroundWork" -> {
            val succeeded = call.argument<Boolean>("succeeded")
            if (succeeded == null) {
              result.error("BAD_ARGUMENT", "finishBackgroundWork needs succeeded", null)
            } else {
              backgroundWork.finished(succeeded)
              result.success(null)
            }
          }
          else -> result.notImplemented()
        }
      }
    }
  }

  override fun onStart() {
    super.onStart()
    backgroundWork.setAppVisible(true)
  }

  override fun onStop() {
    backgroundWork.setAppVisible(false)
    super.onStop()
  }

  // Android 13 and later ask before an app may show notifications; older versions allow them.
  private fun requestNotificationPermission(result: MethodChannel.Result) {
    val granted = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
      checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
      PackageManager.PERMISSION_GRANTED
    if (granted) {
      result.success(true)
      return
    }
    if (notificationPermissionResult != null) {
      result.error("BUSY", "The notification permission dialog is already open", null)
      return
    }
    notificationPermissionResult = result
    requestPermissions(
      arrayOf(Manifest.permission.POST_NOTIFICATIONS),
      NOTIFICATION_PERMISSION_REQUEST,
    )
  }

  override fun onRequestPermissionsResult(
    requestCode: Int,
    permissions: Array<out String>,
    grantResults: IntArray,
  ) {
    super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    if (requestCode == NOTIFICATION_PERMISSION_REQUEST) {
      val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
      notificationPermissionResult?.success(granted)
      notificationPermissionResult = null
    }
  }

  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    if (shouldTakeShare(intent?.flags ?: 0, restored = savedInstanceState != null)) {
      shareChannel?.addPending(sharedUrisOf(intent))
    }
  }

  // singleTask: a share while the app runs arrives here, and the read grants of its URIs last as
  // long as this activity does.
  override fun onNewIntent(intent: Intent) {
    super.onNewIntent(intent)
    setIntent(intent)
    val uris = sharedUrisOf(intent)
    if (uris.isNotEmpty()) {
      shareChannel?.addPending(uris)
      shareChannel?.notifyArrived()
    }
  }

  @Deprecated("FlutterActivity still delivers activity results here")
  @Suppress("DEPRECATION")
  override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
    if (!videoShareOut.onActivityResult(requestCode)) {
      super.onActivityResult(requestCode, resultCode, data)
    }
  }

  @Suppress("DEPRECATION") // The typed getParcelableExtra overloads need API 33; minSdk is 30.
  private fun sharedUrisOf(intent: Intent?): List<String> {
    intent ?: return emptyList()
    val single = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
    val multiple = intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
    return sharedUris(intent.action, single, multiple).map { it.toString() }
  }

  // The add hint's shortcut: sharing starts in Google Photos. False when it isn't installed.
  private fun openGooglePhotos(): Boolean {
    val intent = packageManager.getLaunchIntentForPackage(GOOGLE_PHOTOS_PACKAGE) ?: return false
    return try {
      startActivity(intent)
      true
    } catch (error: ActivityNotFoundException) {
      false
    }
  }

  // The privacy policy, once the parent publishes it: the browser shows it, as the app has no
  // internet access. False for anything but an https link, or when no browser is installed.
  private fun openUrl(url: String): Boolean {
    if (!isWebLink(url)) {
      return false
    }
    val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).addCategory(Intent.CATEGORY_BROWSABLE)
    return try {
      startActivity(intent)
      true
    } catch (error: ActivityNotFoundException) {
      false
    }
  }

  // Feedback: the parent's email app opens with everything filled in and sends it only if they
  // do. ACTION_SENDTO with a mailto: URI offers email apps only. False when there is none.
  private fun sendEmail(to: String, subject: String, body: String): Boolean {
    val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
      .putExtra(Intent.EXTRA_EMAIL, arrayOf(to))
      .putExtra(Intent.EXTRA_SUBJECT, subject)
      .putExtra(Intent.EXTRA_TEXT, body)
    return try {
      startActivity(intent)
      true
    } catch (error: ActivityNotFoundException) {
      false
    }
  }

  // A render takes minutes and the parent watches the result; the screen locking meanwhile would
  // stop the app. The flag only counts while this window is visible. Set through [screenOnHolds].
  private fun keepScreenOn(on: Boolean) {
    if (on) {
      window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    } else {
      window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }
  }

  override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
    appChannel?.setMethodCallHandler(null)
    appChannel = null
    renderChannel?.unregister()
    renderChannel = null
    // Dart can no longer finish its job; the engine took it along.
    backgroundWork.abandon()
    analysisChannel?.unregister()
    analysisChannel = null
    analysisWorker?.shutdownNow()
    analysisWorker = null
    shareChannel?.unregister()
    shareChannel = null
    shareWorker?.shutdownNow()
    shareWorker = null
    super.cleanUpFlutterEngine(flutterEngine)
  }

  private companion object {
    // Must match APP_CHANNEL in lib/app/app_channel.dart.
    const val APP_CHANNEL = "kidsdiary/app"

    const val GOOGLE_PHOTOS_PACKAGE = "com.google.android.apps.photos"

    const val NOTIFICATION_PERMISSION_REQUEST = 1001
  }
}
