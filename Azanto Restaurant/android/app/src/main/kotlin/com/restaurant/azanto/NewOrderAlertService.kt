package com.restaurant.azanto

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Keeps the process alive while a new order rings.
 *
 * With the app closed, the process exists only to handle the push, and Android may
 * kill it as soon as the push is handled, taking the ring and the overlay with it.
 * A foreground service holds it until the order is answered or the ring times out
 * ([NewOrderRingtone] caps that at 2 minutes, inside shortService's 3-minute limit).
 */
class NewOrderAlertService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Active order alert", NotificationManager.IMPORTANCE_LOW)
                    .apply { setSound(null, null) },
            )
        }
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setColor(BRAND_COLOR)
            .setContentTitle("New order waiting")
            .setSilent(true)
            .setOngoing(true)
            .build()
        val type = if (Build.VERSION.SDK_INT >= 34) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SHORT_SERVICE
        } else {
            0
        }
        try {
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, type)
        } catch (t: Throwable) {
            // Some phones refuse a foreground service from the background. Thrown
            // here it would crash the app and take the ring and the overlay with
            // it; without the service they still run, just unprotected.
            Log.w(TAG, "foreground service refused, carrying on without it", t)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    /** shortService's limit: stop, or Android treats it as a crash. */
    override fun onTimeout(startId: Int) {
        stopSelf()
    }

    companion object {
        private const val TAG = "NewOrderAlertService"
        private const val CHANNEL_ID = "order_alert_active"
        private const val NOTIFICATION_ID = 7301
        private const val BRAND_COLOR = 0xFFFA0272.toInt()

        fun start(context: Context) {
            try {
                ContextCompat.startForegroundService(
                    context,
                    Intent(context, NewOrderAlertService::class.java),
                )
            } catch (t: Throwable) {
                // Not allowed right now (a push the server did not send as high
                // priority, for example). The ring still plays, just unprotected.
                Log.w(TAG, "could not start foreground service", t)
            }
        }

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, NewOrderAlertService::class.java))
            } catch (t: Throwable) {
                Log.w(TAG, "could not stop foreground service", t)
            }
        }
    }
}
