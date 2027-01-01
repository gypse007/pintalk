package app.circles.talkloc

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Notification
import android.app.PendingIntent
import android.os.Bundle
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A loud, pop-up channel for "someone wants to talk to you" nudges.
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = getSystemService(NotificationManager::class.java)
            val ch = NotificationChannel("nudge", "Nudges", NotificationManager.IMPORTANCE_HIGH)
            ch.description = "Someone wants to talk to you"
            ch.enableVibration(true)
            ch.enableLights(true)
            ch.lightColor = 0xFF0B6B5D.toInt()
            nm.createNotificationChannel(ch)
        }
    }

    private var island: IslandOverlay? = null

    override fun onDestroy() {
        island?.hide()
        super.onDestroy()
    }

    /** A pop-up notification for arrivals and meet point changes. */
    private fun showAlert(text: String) {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        val open = PendingIntent.getActivity(
            this, 3,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, "nudge")
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH)
        }
        nm.notify(
            text.hashCode(),
            builder
                .setSmallIcon(android.R.drawable.ic_dialog_map)
                .setContentTitle("PinTalk")
                .setContentText(text)
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pintalk/native")

        island?.hide()
        island = IslandOverlay(applicationContext) { action, data ->
            runOnUiThread {
                // "open" brings the app forward; Dart then picks the room.
                if (action == "open") {
                    packageManager.getLaunchIntentForPackage(packageName)?.let { startActivity(it) }
                }
                channel.invokeMethod("island", data + ("action" to action))
            }
        }

        MicService.onToggle = {
            runOnUiThread { channel.invokeMethod("toggleTalk", null) }
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startMic" -> {
                    try {
                        val intent = Intent(this, MicService::class.java)
                        if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent)
                        else startService(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("mic", e.toString(), null)
                    }
                }
                "stopMic" -> {
                    try {
                        MicService.talking = false
                        startService(Intent(this, MicService::class.java).setAction(MicService.ACTION_STOP))
                    } catch (e: Exception) {
                    }
                    result.success(true)
                }
                "talking" -> {
                    try {
                        val on = call.arguments as? Boolean ?: false
                        startService(
                            Intent(this, MicService::class.java)
                                .setAction(MicService.ACTION_TALKING)
                                .putExtra("on", on)
                        )
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("mic", e.toString(), null)
                    }
                }
                "islandAllowed" -> result.success(island?.allowed() == true)
                "islandPermission" -> {
                    try {
                        startActivity(
                            Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:" + packageName)
                            )
                        )
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("settings", e.toString(), null)
                    }
                }
                "islandShow" -> {
                    island?.show(call.arguments as? Map<*, *> ?: emptyMap<String, Any>())
                    result.success(true)
                }
                "islandHide" -> {
                    island?.hide()
                    result.success(true)
                }
                "alert" -> {
                    try {
                        showAlert(call.arguments as? String ?: "")
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("alert", e.toString(), null)
                    }
                }
                "navigate" -> {
                    try {
                        val lat = call.argument<Double>("lat")!!
                        val lng = call.argument<Double>("lng")!!
                        val originLat = call.argument<Double>("originLat")
                        val originLng = call.argument<Double>("originLng")
                        val waypoints = call.argument<List<String>>("waypoints")
                        val uri = StringBuilder("https://www.google.com/maps/dir/?api=1&destination=$lat,$lng")
                        if (originLat != null && originLng != null) {
                            uri.append("&origin=$originLat,$originLng")
                        }
                        if (!waypoints.isNullOrEmpty()) {
                            uri.append("&waypoints=").append(Uri.encode(waypoints.joinToString("|")))
                        }
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(uri.toString())))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("navigate", e.toString(), null)
                    }
                }
                "openUrl" -> {
                    try {
                        val url = call.arguments as? String ?: ""
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("openUrl", e.toString(), null)
                    }
                }
                "shareText" -> {
                    try {
                        val text = call.arguments as? String ?: ""
                        val sendIntent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(sendIntent, "Share via"))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("share", e.toString(), null)
                    }
                }
                "manufacturer" -> result.success(Build.MANUFACTURER ?: "")
                "canFullScreen" -> {
                    if (Build.VERSION.SDK_INT >= 34) {
                        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                        result.success(nm.canUseFullScreenIntent())
                    } else {
                        result.success(true)
                    }
                }
                "openFullScreenSettings" -> {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= 34) {
                            Intent(
                                Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                Uri.parse("package:" + packageName)
                            )
                        } else {
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:" + packageName)
                            )
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("settings", e.toString(), null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
