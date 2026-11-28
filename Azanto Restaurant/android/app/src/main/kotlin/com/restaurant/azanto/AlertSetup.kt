package com.restaurant.azanto

import android.app.ActivityManager
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationManagerCompat

/**
 * Everything a phone must allow before a new order can ring and pop up with the app
 * closed, read in one place for the "Order alert setup" screen, plus the settings
 * screen that fixes each one.
 *
 * Phones differ mostly here: a missing permission or an OEM battery manager is why
 * the same app alerts on one phone and stays silent on another.
 */
object AlertSetup {

    private const val TAG = "AlertSetup"
    private const val ORDER_CHANNEL_ID = "new_order_ringing_v6"

    fun status(context: Context): Map<String, Any?> {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val activity = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager

        val channelBlocked = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.getNotificationChannel(ORDER_CHANNEL_ID)?.importance == NotificationManager.IMPORTANCE_NONE

        return mapOf(
            "manufacturer" to Build.MANUFACTURER.lowercase(),
            "model" to Build.MODEL,
            "sdk" to Build.VERSION.SDK_INT,
            "notifications" to (NotificationManagerCompat.from(context).areNotificationsEnabled() && !channelBlocked),
            "overlay" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(context)),
            "fullScreen" to (Build.VERSION.SDK_INT < 34 || manager.canUseFullScreenIntent()),
            "battery" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                power.isIgnoringBatteryOptimizations(context.packageName)),
            "background" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.P || !activity.isBackgroundRestricted),
            "hasAutostart" to (autostartIntent(context) != null),
        )
    }

    /** Opens the settings screen for [which]; false if this phone has none. */
    fun open(context: Context, which: String): Boolean {
        val pkg = context.packageName
        val intent = when (which) {
            "notifications" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, pkg)
            } else {
                appDetails(pkg)
            }
            "overlay" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$pkg"))
            "fullScreen" -> if (Build.VERSION.SDK_INT >= 34) {
                Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:$pkg"))
            } else {
                null
            }
            "battery" -> Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:$pkg"),
            )
            "autostart" -> autostartIntent(context)
            // Xiaomi keeps "Display pop-up windows while running in the background"
            // and "Show on lock screen" here, apart from Android's own permissions.
            "miuiOther" -> Intent("miui.intent.action.APP_PERM_EDITOR")
                .setClassName(
                    "com.miui.securitycenter",
                    "com.miui.permcenter.permissions.PermissionsEditorActivity",
                )
                .putExtra("extra_pkgname", pkg)
            else -> appDetails(pkg)
        } ?: return false

        for (candidate in listOf(intent, appDetails(pkg))) {
            try {
                candidate.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(candidate)
                return true
            } catch (t: Throwable) {
                Log.w(TAG, "could not open $which settings", t)
            }
        }
        return false
    }

    private fun appDetails(pkg: String) =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg"))

    /** The first OEM Autostart screen that exists on this phone, if any. */
    private fun autostartIntent(context: Context): Intent? {
        val targets = listOf(
            "com.miui.securitycenter" to "com.miui.permcenter.autostart.AutoStartManagementActivity",
            "com.coloros.safecenter" to "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            "com.coloros.safecenter" to "com.coloros.safecenter.startupapp.StartupAppListActivity",
            "com.oplus.safecenter" to "com.oplus.safecenter.permission.startup.StartupAppListActivity",
            "com.oppo.safe" to "com.oppo.safe.permission.startup.StartupAppListActivity",
            "com.iqoo.secure" to "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity",
            "com.vivo.permissionmanager" to "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
            "com.huawei.systemmanager" to "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
            "com.huawei.systemmanager" to "com.huawei.systemmanager.optimize.process.ProtectActivity",
            "com.asus.mobilemanager" to "com.asus.mobilemanager.autostart.AutoStartActivity",
            "com.oneplus.security" to "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity",
            "com.letv.android.letvsafe" to "com.letv.android.letvsafe.AutobootManageActivity",
        )
        for ((pkg, cls) in targets) {
            val intent = Intent().setComponent(ComponentName(pkg, cls))
            if (intent.resolveActivity(context.packageManager) != null) return intent
        }
        return null
    }
}
