package id.aura.app

import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowInsetsController
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the `id.aura.app/device_time` method channel used by the attendance
 * capture flow to enforce that the device clock is automatic (network-provided)
 * before an event is recorded — a defence against timestamp spoofing.
 *
 *  - `isAutomaticTimeEnabled` -> `true` only when BOTH `AUTO_TIME` and
 *    `AUTO_TIME_ZONE` are on, `false` when either is off, `null` when the value
 *    cannot be read (so the Dart side never hard-blocks on an unknown).
 *  - `openDateTimeSettings` -> opens the system Date & Time screen where the
 *    user can enable the automatic clock; returns whether it opened.
 *  - `getElapsedRealtimeMs` -> monotonic milliseconds since boot, including
 *    deep sleep. Unaffected by wall-clock changes. Used by TrustedTimeService.
 *  - `getBootCount` -> the number of times the device has booted (API 24+).
 *    Returns `null` on older devices. Used for reliable reboot detection.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "id.aura.app/device_time"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        continueLaunchScreen()
    }

    /**
     * Makes the hand-off from the launch screen to Flutter invisible. Flutter's
     * first frame is an exact copy of the launch screen (lib/app/startup_view.dart),
     * so nothing has to move or fade:
     *
     *  - Android 11+: the window runs edge to edge under both system bars, as
     *    Android 15+ already enforces, so the Flutter splash is laid out on the
     *    whole screen like the launch screen (otherwise its centred logo sits
     *    half a navigation bar higher on Android 11-14). The bars start
     *    see-through with dark icons, the style Flutter keeps afterwards
     *    (lib/shared/theme/system_bars.dart), rather than Flutter's default
     *    translucent black status bar.
     *  - Android 12+: the system splash screen is taken down at once when
     *    Flutter's first frame is drawn, instead of with the system's default
     *    exit animation (its logo fades out, a reveal sweeps down from the top
     *    and the app slides up 20dp), which looked like the page reloading.
     *    Taking it down resets the system bars to their state before Dart ran,
     *    so Flutter's style is applied again right after.
     */
    private fun continueLaunchScreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
            @Suppress("DEPRECATION") // No effect on Android 15+, see-through there.
            window.statusBarColor = Color.TRANSPARENT
            @Suppress("DEPRECATION")
            window.navigationBarColor = Color.TRANSPARENT
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
            val darkIcons = WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS or
                WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            window.insetsController?.setSystemBarsAppearance(darkIcons, darkIcons)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { splash ->
                splash.remove()
                updateSystemUiOverlays()
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAutomaticTimeEnabled" -> result.success(isAutomaticTimeEnabled())
                    "openDateTimeSettings" -> result.success(openDateTimeSettings())
                    "getElapsedRealtimeMs" -> result.success(getElapsedRealtimeMs())
                    "getBootCount" -> result.success(getBootCount())
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * `true` only when automatic date/time AND automatic time zone are both on,
     * `null` when the settings cannot be read (treated as "not verifiable").
     */
    private fun isAutomaticTimeEnabled(): Boolean? {
        return try {
            val autoTime = Settings.Global.getInt(contentResolver, Settings.Global.AUTO_TIME)
            val autoZone = Settings.Global.getInt(contentResolver, Settings.Global.AUTO_TIME_ZONE)
            autoTime == 1 && autoZone == 1
        } catch (_: Settings.SettingNotFoundException) {
            null
        }
    }

    private fun openDateTimeSettings(): Boolean {
        return try {
            startActivity(
                Intent(Settings.ACTION_DATE_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            true
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Monotonic milliseconds since boot, including deep sleep. Unaffected by
     * wall-clock changes. Resets on reboot.
     */
    private fun getElapsedRealtimeMs(): Long = SystemClock.elapsedRealtime()

    /**
     * The number of times the device has booted. Available on API 24+ (Android
     * 7.0). Returns `null` on older devices or if the setting cannot be read.
     */
    private fun getBootCount(): Int? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return null
        return try {
            Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT)
        } catch (_: Settings.SettingNotFoundException) {
            null
        }
    }
}
