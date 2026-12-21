package id.aura.app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.File
import java.util.UUID
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Picks one attachment (Izin Datang Terlambat, izin/sakit) with the Android
 * document picker and copies it into the app cache, never holding more than a
 * small buffer of it in memory.
 *
 * It replaces only the reading part of `file_selector_android`, which loads the
 * whole file into memory and sends it over the platform channel before the
 * app can check its size, so a large file ends the app with an
 * OutOfMemoryError (flutter/flutter#141002). The picker the user sees is the
 * same: `ACTION_OPEN_DOCUMENT` with the same MIME filter, built the same way.
 *
 * Reading happens off the main thread, so a slow cloud document cannot freeze
 * the app. A document is refused as soon as it is known to exceed `maxBytes`:
 * from the size its provider reports, before anything is read, or else while
 * copying, which stops one buffer past the limit. A refused, failed or
 * cancelled pick leaves no copy behind; copies older than a week are removed
 * on the next pick.
 *
 * Channel `id.aura.app/attachment_picker`, method `pickFile` with `mimeTypes`,
 * `extensions` and `maxBytes`. Answers `null` (cancelled), `{path, name,
 * size, mimeType}`, `{tooLarge: true, name, size}` (size: at least the bytes
 * read when the provider did not report one), or the error `read_failed`.
 */
class AttachmentPickerPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler,
    PluginRegistry.ActivityResultListener {

    private class Pending(val result: MethodChannel.Result, val maxBytes: Long)

    private sealed class Outcome {
        data class Copied(val file: File, val size: Long, val mimeType: String?) : Outcome()
        data class TooLarge(val name: String, val size: Long) : Outcome()
        data class Failed(val message: String) : Outcome()
    }

    private var channel: MethodChannel? = null
    private var context: Context? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pending: Pending? = null
    private var io: ExecutorService? = null
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        io = Executors.newSingleThreadExecutor()
        channel = MethodChannel(binding.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        io?.shutdown()
        io = null
        context = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
        // The activity is gone for good: its picker result can no longer
        // arrive, so the pick ends as cancelled instead of waiting forever.
        pending?.result?.success(null)
        pending = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "pickFile") {
            result.notImplemented()
            return
        }
        val activity = activityBinding?.activity
        if (activity == null) {
            result.error("no_activity", "Pemilih file tidak dapat dibuka.", null)
            return
        }
        if (pending != null) {
            // A pick is already open (a second tap): this one does nothing.
            result.success(null)
            return
        }
        val maxBytes = (call.argument<Number>("maxBytes") ?: 0).toLong()
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
        setMimeTypes(
            intent,
            call.argument<List<String>>("mimeTypes").orEmpty(),
            call.argument<List<String>>("extensions").orEmpty(),
        )
        pending = Pending(result, maxBytes)
        try {
            activity.startActivityForResult(intent, REQUEST_CODE)
        } catch (e: Exception) {
            pending = null
            result.error("no_picker", e.message ?: "Pemilih file tidak tersedia.", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val request = pending ?: return true
        pending = null
        val uri = data?.data
        val context = context
        val io = io
        if (resultCode != Activity.RESULT_OK || uri == null || context == null || io == null) {
            request.result.success(null)
            return true
        }
        io.execute {
            val outcome = copyWithinLimit(context, uri, request.maxBytes)
            main.post { reply(request.result, outcome) }
        }
        return true
    }

    private fun reply(result: MethodChannel.Result, outcome: Outcome) {
        when (outcome) {
            is Outcome.Copied -> result.success(
                mapOf(
                    "path" to outcome.file.path,
                    "name" to outcome.file.name,
                    "size" to outcome.size,
                    "mimeType" to outcome.mimeType,
                ),
            )
            is Outcome.TooLarge -> result.success(
                mapOf("tooLarge" to true, "name" to outcome.name, "size" to outcome.size),
            )
            is Outcome.Failed -> result.error("read_failed", outcome.message, null)
        }
    }

    private fun copyWithinLimit(context: Context, uri: Uri, maxBytes: Long): Outcome {
        val resolver = context.contentResolver
        var displayName: String? = null
        var reportedSize: Long? = null
        try {
            resolver.query(uri, null, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIndex >= 0 && !cursor.isNull(nameIndex)) {
                        displayName = cursor.getString(nameIndex)
                    }
                    val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
                    // Providers of remote documents may not know the size.
                    if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
                        reportedSize = cursor.getLong(sizeIndex)
                    }
                }
            }
        } catch (_: Exception) {
            // Name and size are optional: the copy below measures the size.
        }

        val mimeType = try {
            resolver.getType(uri)
        } catch (_: Exception) {
            null
        }
        val fileName = fileNameFor(displayName, mimeType)

        reportedSize?.let { size ->
            if (size > maxBytes) return Outcome.TooLarge(fileName, size)
        }

        val root = File(context.cacheDir, CACHE_DIR)
        removeStaleCopies(root)
        val directory = File(root, UUID.randomUUID().toString())
        try {
            if (!directory.mkdirs()) return Outcome.Failed("Folder sementara tidak dapat dibuat.")
            val target = File(directory, fileName)
            // The name comes from another app: the copy must stay in its folder.
            if (target.canonicalFile.parentFile != directory.canonicalFile) {
                directory.deleteRecursively()
                return Outcome.Failed("Nama file tidak valid.")
            }
            val input = resolver.openInputStream(uri)
                ?: run {
                    directory.deleteRecursively()
                    return Outcome.Failed("File tidak dapat dibuka.")
                }
            var copied = 0L
            input.use { source ->
                target.outputStream().use { output ->
                    val buffer = ByteArray(BUFFER_BYTES)
                    while (true) {
                        val read = source.read(buffer)
                        if (read < 0) break
                        copied += read
                        if (copied > maxBytes) {
                            output.close()
                            directory.deleteRecursively()
                            return Outcome.TooLarge(fileName, maxOf(copied, reportedSize ?: 0L))
                        }
                        output.write(buffer, 0, read)
                    }
                }
            }
            return Outcome.Copied(target, copied, mimeType)
        } catch (e: Exception) {
            // Unreadable document, revoked access, a cloud document that
            // cannot be downloaded, a full disk: no partial copy is kept.
            directory.deleteRecursively()
            return Outcome.Failed(e.message ?: e.javaClass.simpleName)
        }
    }

    /** Copies from earlier picks that were never removed by the app. */
    private fun removeStaleCopies(root: File) {
        val now = System.currentTimeMillis()
        root.listFiles()?.forEach { copy ->
            if (now - copy.lastModified() > STALE_AFTER_MS) copy.deleteRecursively()
        }
    }

    private companion object {
        const val CHANNEL = "id.aura.app/attachment_picker"

        /** Unique among the request codes of this activity's plugins. */
        const val REQUEST_CODE = 0x4A71

        /** Read by the app to delete a copy once it is no longer needed. */
        const val CACHE_DIR = "aura_attachments"

        const val BUFFER_BYTES = 64 * 1024

        val STALE_AFTER_MS = TimeUnit.DAYS.toMillis(7)

        /**
         * The MIME filter, built as `file_selector_android` builds it: the
         * given MIME types plus those of the given extensions; one type is
         * set directly, several go in `EXTRA_MIME_TYPES` under a wildcard.
         */
        fun setMimeTypes(intent: Intent, mimeTypes: List<String>, extensions: List<String>) {
            val all = LinkedHashSet<String>(mimeTypes)
            val map = MimeTypeMap.getSingleton()
            extensions.forEach { extension ->
                map.getMimeTypeFromExtension(extension)?.let { all.add(it) }
            }
            when {
                all.isEmpty() -> intent.type = "*/*"
                all.size == 1 -> intent.type = all.first()
                else -> {
                    intent.type = "*/*"
                    intent.putExtra(Intent.EXTRA_MIME_TYPES, all.toTypedArray())
                }
            }
        }

        /**
         * The copy's name, as `file_selector_android` names it: the provider's
         * display name without any folder part or "..", with the extension of
         * the document's MIME type when one is known.
         */
        fun fileNameFor(displayName: String?, mimeType: String?): String {
            val extension = mimeType
                ?.let { MimeTypeMap.getSingleton().getExtensionFromMimeType(it) }
                ?.let { sanitize(it) }
                ?.takeIf { it.isNotEmpty() }
            val name = sanitize(displayName)?.takeIf { it.isNotBlank() && it != "." }
            return when {
                name == null -> if (extension == null) "lampiran" else "lampiran.$extension"
                extension == null -> name
                else -> "${baseName(name)}.$extension"
            }
        }

        private fun sanitize(name: String?): String? =
            name?.substringAfterLast('/')?.replace("..", "_")?.replace('\u0000', '_')

        private fun baseName(name: String): String {
            val dot = name.lastIndexOf('.')
            return if (dot <= 0) name else name.substring(0, dot)
        }
    }
}
