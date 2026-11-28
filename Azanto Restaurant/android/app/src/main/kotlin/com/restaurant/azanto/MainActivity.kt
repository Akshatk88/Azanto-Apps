package com.restaurant.azanto

import android.app.NotificationManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val ORDER_ACTION_CHANNEL = "app.foodrestaurant/new_order_action"
    private val TAG = "MainActivity"

    /**
     * Held so a decision arriving from the notification can be pushed at Dart
     * immediately, instead of waiting for the next time Dart happens to poll.
     */
    private var actionChannel: MethodChannel? = null

    /**
     * True once Dart has asked for pending decisions, so its handler is attached.
     * Anything pushed earlier is silently dropped by the channel: on a cold start from
     * the overlay's Accept that lost the decision, and the order was never accepted.
     */
    private var dartReady = false

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // Before super: the decision must be parked before Dart starts asking.
        takeOrderAction(intent)
        super.onCreate(savedInstanceState)
    }

    /**
     * Accept pressed on the notification opens this activity directly (Android 12+
     * forbids doing it from a receiver). Taken once: cleared so a recreated activity
     * does not accept the order a second time.
     */
    private fun takeOrderAction(intent: Intent?) {
        val action = intent?.getStringExtra(NewOrderNotifier.EXTRA_ORDER_ACTION) ?: return
        val orderId = intent.getStringExtra(NewOrderNotifier.EXTRA_ORDER_ID)
        intent.removeExtra(NewOrderNotifier.EXTRA_ORDER_ACTION)
        if (orderId.isNullOrBlank()) return
        Log.i(TAG, "order action from notification: $action $orderId")
        NewOrderActionReceiver.record(
            applicationContext,
            orderId,
            accepted = action == NewOrderNotifier.ACTION_ACCEPT,
        )
    }

    override fun onResume() {
        super.onResume()
        AppForeground.isForeground = true
        Log.d(TAG, "AppForeground.isForeground = true")
        if (dartReady && PendingOrderAction.hasPending()) {
            actionChannel?.invokeMethod("onOrderAction", PendingOrderAction.consume())
        }
    }

    override fun onPause() {
        AppForeground.isForeground = false
        Log.d(TAG, "AppForeground.isForeground = false")
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ORDER_ACTION_CHANNEL)
            .also { channel ->
                actionChannel = channel

                channel.setMethodCallHandler { call, result ->
                    when (call.method) {
                        // Read-and-clear. Dart calls this on start and on resume, which
                        // is the path that matters when the app was killed: no engine
                        // existed when the button was pressed, so the decision has to
                        // wait for Dart rather than the other way round.
                        "consumePendingAction" -> {
                            dartReady = true
                            // Lets a Reject pressed on the notification reach Dart
                            // without the app being brought to the foreground.
                            // invokeMethod must be called from the main thread; the
                            // post keeps that true regardless of who calls set().
                            PendingOrderAction.listener = { action ->
                                runOnUiThread { actionChannel?.invokeMethod("onOrderAction", action) }
                            }
                            result.success(PendingOrderAction.consume())
                        }
                        "hasPendingAction" -> result.success(PendingOrderAction.hasPending())
                        "dismissOrderAlert" -> {
                            NewOrderNotifier.dismiss(
                                applicationContext,
                                call.argument<String>("orderId"),
                            )
                            result.success(true)
                        }
                        // Used when the order is answered inside the app, so the alert
                        // and its ringing stop there too.
                        // Android 14+ can withhold the full-screen alert, which is
                        // what wakes a locked phone for a new order.
                        "needsFullScreenPermission" -> {
                            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                            result.success(
                                Build.VERSION.SDK_INT >= 34 && !manager.canUseFullScreenIntent(),
                            )
                        }
                        "openFullScreenSettings" -> {
                            try {
                                startActivity(
                                    Intent(
                                        Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                        Uri.parse("package:$packageName"),
                                    ),
                                )
                                result.success(true)
                            } catch (t: Throwable) {
                                Log.e(TAG, "Could not open full-screen settings", t)
                                result.success(false)
                            }
                        }
                        "alertSetupStatus" -> result.success(AlertSetup.status(this))
                        "openAlertSetting" -> result.success(
                            AlertSetup.open(this, call.argument<String>("which") ?: ""),
                        )
                        "stopAlertSound" -> {
                            NewOrderRingtone.stop(null)
                            result.success(true)
                        }
                        "startAlertSound" -> {
                            val orderId = call.argument<String>("orderId") ?: "new_order"
                            val ringMillis = (call.argument<Number>("ringMillis")?.toLong()) ?: 60000L
                            NewOrderRingtone.start(applicationContext, orderId, ringMillis)
                            result.success(true)
                        }
                        "showOrderAlert" -> {
                            val data = call.argument<Map<String, Any>>("data")
                            if (data != null) {
                                val stringMap = data.mapValues { it.value.toString() }
                                NewOrderNotifier.show(applicationContext, stringMap)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        }
                        else -> result.notImplemented()
                    }
                }
            }
    }

    /**
     * A decision taken on the notification while the app was already running. onCreate
     * has come and gone, so Dart would not otherwise learn about it until its next
     * poll — push it now so Accept feels immediate.
     */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        takeOrderAction(intent)
        if (dartReady && PendingOrderAction.hasPending()) {
            actionChannel?.invokeMethod("onOrderAction", PendingOrderAction.consume())
        }
    }

    /** The engine is going away; a stale listener would invoke a dead channel. */
    override fun onDestroy() {
        PendingOrderAction.listener = null
        actionChannel = null
        dartReady = false
        super.onDestroy()
    }
}
