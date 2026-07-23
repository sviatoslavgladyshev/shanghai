package com.ateno.app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.ateno/scan_live_activity"
        private const val SUBSCRIPTION_MANAGEMENT_CHANNEL = "com.ateno/subscription_management"
        private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 9081
        private const val SCAN_PROGRESS_NOTIFICATION_ID = 9082
        private const val SCAN_PROGRESS_CHANNEL_ID = "design_generation_progress"
        private const val SCAN_PROGRESS_CHANNEL_NAME = "Design generation"
        private const val SCAN_PROGRESS_CHANNEL_DESCRIPTION =
            "Background room design generation progress"
        private const val SCAN_UPDATE_CHANNEL_ID = "design_generation_updates"
        private const val SCAN_UPDATE_CHANNEL_NAME = "Design updates"
        private const val SCAN_UPDATE_CHANNEL_DESCRIPTION =
            "Design completion and failure updates"
    }

    private var pendingNotificationPermissionResult: MethodChannel.Result? = null
    private var scanLiveActivityChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        )
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "requestNotificationPermission" -> requestNotificationPermission(result)
                "takePendingDesignLaunch" -> takePendingDesignLaunch(result)
                "start", "update" -> showDesignProgress(call.arguments, result)
                "end", "complete" -> endDesignProgress(result)
                "dismiss" -> result.success(null)
                "notify" -> showScanUpdate(call.arguments, result)
                else -> result.notImplemented()
            }
        }
        scanLiveActivityChannel = channel

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SUBSCRIPTION_MANAGEMENT_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openManageSubscriptions" -> openManageSubscriptions(call.arguments, result)
                else -> result.notImplemented()
            }
        }
    }

    private fun openManageSubscriptions(arguments: Any?, result: MethodChannel.Result) {
        val payload = arguments as? Map<*, *>
        val productId = (payload?.get("productId") as? String)?.trim()
        val uri = Uri.parse("https://play.google.com/store/account/subscriptions")
            .buildUpon()
            .appendQueryParameter("package", packageName)
            .apply {
                if (!productId.isNullOrEmpty()) {
                    appendQueryParameter("sku", productId)
                }
            }
            .build()

        val playIntent = Intent(Intent.ACTION_VIEW, uri).apply {
            setPackage("com.android.vending")
            addCategory(Intent.CATEGORY_BROWSABLE)
        }

        val fallbackIntent = Intent(Intent.ACTION_VIEW, uri).apply {
            addCategory(Intent.CATEGORY_BROWSABLE)
        }

        try {
            if (playIntent.resolveActivity(packageManager) != null) {
                startActivity(playIntent)
            } else {
                startActivity(fallbackIntent)
            }
            result.success(null)
        } catch (error: Exception) {
            result.error(
                "open_manage_subscriptions_failed",
                error.localizedMessage,
                null
            )
        }
    }

    private var pendingDesignLaunch: Map<String, String?>? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val launch = parseDesignLaunch(intent)
        pendingDesignLaunch = launch
        // Pushes a ping to Dart so a widget/notification tap is picked up
        // immediately even when the app is already in the foreground — in
        // that case there is no Flutter lifecycle transition for the Dart
        // side to react to, since the activity was already resumed.
        if (launch != null) {
            scanLiveActivityChannel?.invokeMethod("pendingDesignLaunchAvailable", null)
        }
    }

    private fun takePendingDesignLaunch(result: MethodChannel.Result) {
        val launch = pendingDesignLaunch ?: parseDesignLaunch(intent)
        pendingDesignLaunch = null
        result.success(launch)
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }

        val hasPermission = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED

        if (hasPermission) {
            result.success(true)
            return
        }

        if (pendingNotificationPermissionResult != null) {
            result.error(
                "permission_in_progress",
                "Notification permission request already in progress",
                null
            )
            return
        }

        pendingNotificationPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            NOTIFICATION_PERMISSION_REQUEST_CODE
        )
    }

    private fun showDesignProgress(arguments: Any?, result: MethodChannel.Result) {
        ensureNotificationChannels()
        if (!hasNotificationPermission()) {
            result.success(null)
            return
        }

        val payload = payloadFrom(arguments, result) ?: return
        val stage = payload["stage"] as? String ?: "generating2D"
        val designName = cleanText(payload["designName"] as? String)
        val title = designName ?: "Creating your room design"
        val progress = ((payload["progress"] as? Number)?.toDouble() ?: 0.0).coerceIn(0.0, 1.0)
        val message = progressMessageFor(stage, progress)
        val progressPercent = (progress * 100).toInt()
        val progressReliable = payload["progressReliable"] as? Boolean ?: false

        val builder = NotificationCompat.Builder(this, SCAN_PROGRESS_CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle(title)
            .setContentText(message)
            .setStyle(NotificationCompat.BigTextStyle().bigText(message))
            .setProgress(100, progressPercent, !progressReliable)
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .setAutoCancel(false)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setContentIntent(buildDesignPendingIntent(payload, action = "open_generation"))

        NotificationManagerCompat.from(this).notify(SCAN_PROGRESS_NOTIFICATION_ID, builder.build())
        result.success(null)
    }

    private fun endDesignProgress(result: MethodChannel.Result) {
        if (hasNotificationPermission()) {
            NotificationManagerCompat.from(this).cancel(SCAN_PROGRESS_NOTIFICATION_ID)
        }
        result.success(null)
    }

    private fun showScanUpdate(arguments: Any?, result: MethodChannel.Result) {
        ensureNotificationChannels()
        if (!hasNotificationPermission()) {
            result.success(null)
            return
        }

        val payload = payloadFrom(arguments, result) ?: return
        val stage = payload["stage"] as? String ?: "done"
        val isFailure = stage == "failed"
        val title = if (isFailure) {
            "Your design couldn’t be completed"
        } else {
            "Your design is ready"
        }
        val message = if (isFailure) {
            "Open Ateno to try again."
        } else {
            cleanText(payload["designName"] as? String)
                ?: "Open your new room design."
        }
        val actionLabel = if (isFailure) "Try again" else "Open design"
        val notificationId = if (isFailure) {
            SCAN_PROGRESS_NOTIFICATION_ID + 2
        } else {
            SCAN_PROGRESS_NOTIFICATION_ID + 1
        }
        val contentIntent = buildDesignPendingIntent(
            payload,
            action = if (isFailure) "retry_generation" else "open_design"
        )

        val notification = NotificationCompat.Builder(this, SCAN_UPDATE_CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle(title)
            .setContentText(message)
            .setStyle(NotificationCompat.BigTextStyle().bigText(message))
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setContentIntent(contentIntent)
            .addAction(
                R.mipmap.launcher_icon,
                actionLabel,
                contentIntent
            )
            .build()

        NotificationManagerCompat.from(this).notify(notificationId, notification)
        result.success(null)
    }

    private fun payloadFrom(arguments: Any?, result: MethodChannel.Result): Map<*, *>? {
        val payload = arguments as? Map<*, *>
        if (payload == null) {
            result.error(
                "invalid_args",
                "Expected map payload for scan activity call",
                null
            )
            return null
        }
        return payload
    }

    private fun buildDesignPendingIntent(payload: Map<*, *>, action: String): PendingIntent? {
        val designId = cleanText(payload["designId"] as? String)
        val uriBuilder = Uri.Builder()
            .scheme("ateno")
            .authority("design-generation")
            .appendQueryParameter("action", action)
        if (!designId.isNullOrEmpty()) {
            uriBuilder.appendQueryParameter("designId", designId)
        }
        val uri = uriBuilder.build()

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            this.action = Intent.ACTION_VIEW
            data = uri
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("ateno_action", action)
            if (!designId.isNullOrEmpty()) {
                putExtra("designId", designId)
            }
        }
        val immutableFlag =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val requestCode = ("$action:${designId.orEmpty()}").hashCode()
        return PendingIntent.getActivity(
            this,
            requestCode,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag
        )
    }

    private fun progressMessageFor(stage: String, progress: Double): String {
        return when (stage) {
            "generating3D" -> "Finalizing your design"
            "done" -> "Finalizing your design"
            else -> when {
                progress < 0.15 -> "Creating your room design"
                progress < 0.4 -> "Preparing your concept"
                progress < 0.85 -> "Generating your new look"
                else -> "Finalizing your design"
            }
        }
    }

    private fun cleanText(value: String?): String? {
        val trimmed = value?.trim()
        if (trimmed.isNullOrEmpty()) return null
        return trimmed
    }

    private fun parseDesignLaunch(intent: Intent?): Map<String, String?>? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val uri = intent.data ?: return null
        if (uri.scheme != "ateno") return null

        // Keep this host list in sync with `captureDesignLaunch` on iOS
        // (ScanLiveActivityManager.swift) and the action handling in
        // `lib/ui/my_app.dart` — this is the single source of truth for
        // what `ateno://<host>` deep links this app understands.
        return when (uri.host) {
            "scan-room" -> mapOf("action" to "scan_room", "designId" to null)
            "design-generation" -> mapOf(
                "action" to (uri.getQueryParameter("action") ?: intent.getStringExtra("ateno_action")),
                "designId" to (uri.getQueryParameter("designId") ?: intent.getStringExtra("designId"))
            )
            else -> null
        }
    }

    private fun ensureNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return

        val manager = getSystemService(NotificationManager::class.java) ?: return

        if (manager.getNotificationChannel(SCAN_PROGRESS_CHANNEL_ID) == null) {
            val progressChannel = NotificationChannel(
                SCAN_PROGRESS_CHANNEL_ID,
                SCAN_PROGRESS_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = SCAN_PROGRESS_CHANNEL_DESCRIPTION
            }
            manager.createNotificationChannel(progressChannel)
        }

        if (manager.getNotificationChannel(SCAN_UPDATE_CHANNEL_ID) == null) {
            val updateChannel = NotificationChannel(
                SCAN_UPDATE_CHANNEL_ID,
                SCAN_UPDATE_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = SCAN_UPDATE_CHANNEL_DESCRIPTION
            }
            manager.createNotificationChannel(updateChannel)
        }
    }

    private fun hasNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)

        if (requestCode != NOTIFICATION_PERMISSION_REQUEST_CODE) return

        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingNotificationPermissionResult?.success(granted)
        pendingNotificationPermissionResult = null
    }
}
