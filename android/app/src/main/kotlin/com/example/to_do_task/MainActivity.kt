package com.example.to_do_task

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

// FlutterFragmentActivity: needed for the fingerprint prompt (App lock).
class MainActivity : FlutterFragmentActivity() {

    /** Waiting for the phone's contact picker ("pickContact"). */
    private var contactResult: MethodChannel.Result? = null
    private val pickContactCode = 4711

    @Deprecated("Simple and enough here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickContactCode) return
        val result = contactResult ?: return
        contactResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        // The picker lets us read only the one row the user chose,
        // so no contacts permission is needed.
        try {
            val phone = android.provider.ContactsContract.CommonDataKinds.Phone.NUMBER
            val name = android.provider.ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME
            contentResolver.query(uri, arrayOf(phone, name), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    result.success(mapOf(
                        "number" to (c.getString(0) ?: ""),
                        "name" to (c.getString(1) ?: ""),
                    ))
                    return
                }
            }
            result.success(null)
        } catch (e: Exception) {
            result.success(null)
        }
    }

    /** App icon choices: launcher aliases in AndroidManifest.xml. */
    private val icons = listOf("classic", "ocean", "violet", "sunset", "forest")

    private fun alias(name: String) =
        // The icon aliases live in the code's package, which is not the app id
        // on Google Play (com.ahmedhazem.taskly).
        ComponentName(this, "${javaClass.`package`!!.name}.Icon${name.replaceFirstChar { it.uppercase() }}")

    private fun currentIcon(): String = icons.firstOrNull { name ->
        val s = packageManager.getComponentEnabledSetting(alias(name))
        if (name == "classic") s != PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        else s == PackageManager.COMPONENT_ENABLED_STATE_ENABLED
    } ?: "classic"

    /** Turns on one icon and off the others (the launcher updates soon). */
    private fun setIcon(name: String) {
        if (name !in icons) return
        for (other in icons) {
            val on = other == name
            packageManager.setComponentEnabledSetting(
                alias(other),
                if (on) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
    }


    /**
     * "taskly/launcher": a task can open another app (lib/core/launcher).
     *  - apps():           apps on the home screen: name, package, icon (PNG)
     *  - openApp(package): opens that app
     *  - openUri(uri):     tel: opens the dialer (number ready, no call
     *                      permission needed), other links open their app
     */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "taskly/launcher")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "apps" -> Executors.newSingleThreadExecutor().execute {
                        val list = try { installedApps() } catch (e: Exception) { emptyList() }
                        runOnUiThread { result.success(list) }
                    }
                    "openApp" -> {
                        val pkg = call.argument<String>("package") ?: ""
                        val launch = packageManager.getLaunchIntentForPackage(pkg)
                        if (launch == null) {
                            result.success(false)
                        } else {
                            startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(true)
                        }
                    }
                    // "Add to calendar": the phone's calendar app opens with
                    // the event filled in (no calendar permission needed).
                    "pickContact" -> {
                        contactResult?.success(null)
                        contactResult = result
                        val pick = Intent(Intent.ACTION_PICK).setType(
                            android.provider.ContactsContract.CommonDataKinds.Phone.CONTENT_TYPE)
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(pick, pickContactCode)
                        } catch (e: Exception) {
                            contactResult = null
                            result.success(null)
                        }
                    }
                    // Country of the SIM card (or network), e.g. "eg".
                    "simCountry" -> {
                        val tm = getSystemService(TELEPHONY_SERVICE) as? android.telephony.TelephonyManager
                        val iso = tm?.simCountryIso?.takeIf { it.isNotBlank() }
                            ?: tm?.networkCountryIso?.takeIf { it.isNotBlank() }
                            ?: java.util.Locale.getDefault().country
                        result.success(iso.lowercase())
                    }
                    "getIcon" -> result.success(currentIcon())
                    "setIcon" -> {
                        setIcon(call.argument<String>("name") ?: "classic")
                        result.success(true)
                    }
                    "addToCalendar" -> {
                        val begin = call.argument<Number>("begin")?.toLong() ?: 0L
                        val intent = Intent(Intent.ACTION_INSERT)
                            .setData(android.provider.CalendarContract.Events.CONTENT_URI)
                            .putExtra(android.provider.CalendarContract.Events.TITLE, call.argument<String>("title"))
                            .putExtra(android.provider.CalendarContract.Events.DESCRIPTION, call.argument<String>("notes"))
                            .putExtra(android.provider.CalendarContract.EXTRA_EVENT_BEGIN_TIME, begin)
                            .putExtra(android.provider.CalendarContract.EXTRA_EVENT_END_TIME, begin + 30 * 60 * 1000)
                            .putExtra(android.provider.CalendarContract.EXTRA_EVENT_ALL_DAY, call.argument<Boolean>("allDay") ?: false)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        try {
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "restartApp" -> {
                        // Open Taskly again in a fresh process (a new
                        // Shorebird patch runs after this).
                        val launch = packageManager.getLaunchIntentForPackage(packageName)
                        result.success(null)
                        if (launch?.component != null) {
                            startActivity(Intent.makeRestartActivityTask(launch.component))
                        }
                        Runtime.getRuntime().exit(0)
                    }
                    "openUri" -> {
                        val uri = Uri.parse(call.argument<String>("uri") ?: "")
                        val action = if (uri.scheme == "tel") Intent.ACTION_DIAL else Intent.ACTION_VIEW
                        try {
                            startActivity(Intent(action, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun installedApps(): List<Map<String, Any>> {
        val pm = packageManager
        val main = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(main, 0)
            .filter { it.activityInfo.packageName != packageName }
            .distinctBy { it.activityInfo.packageName }
            .map { info ->
                mapOf(
                    "name" to info.loadLabel(pm).toString(),
                    "package" to info.activityInfo.packageName,
                    "icon" to iconPng(info.loadIcon(pm)),
                )
            }
            .sortedBy { (it["name"] as String).lowercase() }
    }

    private fun iconPng(d: android.graphics.drawable.Drawable): ByteArray {
        val size = 96
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        d.setBounds(0, 0, size, size)
        d.draw(canvas)
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
        return out.toByteArray()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showOverLockScreenIfAlarm(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        showOverLockScreenIfAlarm(intent)
    }

    /**
     * An alarm task opens the app from its notification. Only then may the
     * app show on top of the lock screen and turn the screen on.
     * Opened any other way, the lock screen stays safe.
     */
    private fun showOverLockScreenIfAlarm(intent: Intent?) {
        val fromNotification = intent?.action == "SELECT_NOTIFICATION"
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(fromNotification)
            setTurnScreenOn(fromNotification)
        }
    }
}
