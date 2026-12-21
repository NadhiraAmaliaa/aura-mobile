package id.aura.app

import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsetsController
import android.view.animation.PathInterpolator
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

    /** Before Android 12: the copy of the launch screen kept over Flutter. */
    private var launchScreenCopy: View? = null

    /**
     * Hands over from the launch screen to the Flutter splash in one continuous
     * movement. The Flutter splash (lib/app/startup_view.dart) draws the same
     * pale blue and the same logo at the same place, plus the AURA backdrop's
     * curves, so as the plain launch screen dissolves away the logo stays put
     * and only the curves appear:
     *
     *  - Android 11+: the window runs edge to edge under both system bars, as
     *    Android 15+ already enforces, so the Flutter splash is laid out on the
     *    whole screen like the launch screen (otherwise its centred logo sits
     *    half a navigation bar higher on Android 11-14). The bars start
     *    see-through with dark icons, the style Flutter keeps afterwards
     *    (lib/shared/theme/system_bars.dart), rather than Flutter's default
     *    translucent black status bar.
     *  - Android 12+: once Flutter's first frame is drawn, the system splash
     *    screen dissolves, instead of the system's default exit animation (its
     *    logo fades out and back, a reveal sweeps down from the top and the app
     *    slides up 20dp). Taking it down resets the system bars to their state
     *    before Dart ran, so Flutter's style is applied again right after.
     *  - Before Android 12 the launch screen is the launch theme's window
     *    background, which would vanish the moment Flutter draws: a copy of it
     *    stays over Flutter and dissolves the same way.
     *
     * The dissolve runs here, natively, because only here is it known when the
     * launch screen actually leaves: animated from Flutter, it ran while
     * Flutter was still hidden behind the launch screen and was over before
     * anything showed.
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
                dissolve(splash) {
                    splash.remove()
                    updateSystemUiOverlays()
                }
            }
        } else {
            launchScreenCopy = View(this).apply {
                background = getDrawable(R.drawable.launch_background)
            }.also {
                addContentView(
                    it,
                    ViewGroup.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.MATCH_PARENT,
                    ),
                )
            }
        }
    }

    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        val copy = launchScreenCopy ?: return
        launchScreenCopy = null
        dissolve(copy) { (copy.parent as? ViewGroup)?.removeView(copy) }
    }

    /** Fades [view] out over the Flutter splash beneath it, then runs [done]. */
    private fun dissolve(view: View, done: () -> Unit) {
        view.animate()
            .alpha(0f)
            .setDuration(LAUNCH_SCREEN_DISSOLVE_MS)
            .setInterpolator(PathInterpolator(0.4f, 0f, 0.2f, 1f))
            .withEndAction(done)
            .start()
    }

    private companion object {
        /** As long as the backdrop's own fade-in where Flutter runs it (iOS). */
        const val LAUNCH_SCREEN_DISSOLVE_MS = 450L
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Reads picked attachments without loading them into memory; see
        // AttachmentPickerPlugin and lib/core/files/attachment_file_selector.dart.
        flutterEngine.plugins.add(AttachmentPickerPlugin())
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
