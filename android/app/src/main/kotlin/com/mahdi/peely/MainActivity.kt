package com.mahdi.peely

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.webkit.MimeTypeMap
import java.io.File
import java.util.concurrent.Executors
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private companion object {
        const val CHANNEL = "peely/whatsapp"
        const val ADD_PACK_REQUEST = 4201
        const val MEDIA_CHANNEL = "peely/media"
        const val PICK_MEDIA_REQUEST = 4202

        // Formats the editor can open. Asking for these keeps odd files
        // (RAW photos, AVI and so on) out of file managers' lists.
        val IMAGE_TYPES = arrayOf("image/jpeg", "image/png", "image/webp", "image/heic", "image/heif", "image/gif", "image/bmp")
        val VIDEO_TYPES = arrayOf("video/mp4", "video/3gpp", "video/webm", "video/quicktime", "video/x-matroska", "video/mpeg")
        const val ENABLE_STICKER_PACK = "com.whatsapp.intent.action.ENABLE_STICKER_PACK"
        val WHATSAPP_PACKAGES = listOf("com.whatsapp", "com.whatsapp.w4b")
    }

    /** The Flutter call waiting for WhatsApp to answer. */
    private var pendingAdd: MethodChannel.Result? = null

    /** The Flutter call waiting for the user to pick a photo or video. */
    private var pendingPick: MethodChannel.Result? = null
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "addPack" -> {
                        val id = call.argument<String>("id")
                        val name = call.argument<String>("name")
                        if (id == null || name == null) {
                            result.error("bad_args", "Missing pack id or name.", null)
                        } else {
                            addPack(id, name, result)
                        }
                    }
                    "addedPacks" -> {
                        val ids = call.argument<List<String>>("ids").orEmpty()
                        result.success(ids.filter(::isAdded))
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pick" -> pickMedia(
                        video = call.argument<Boolean>("video") ?: false,
                        title = call.argument<String>("title") ?: "",
                        result = result,
                    )
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Lets the user choose which app to pick from (the phone's gallery,
     * its file manager, Google Photos...), the same chooser other apps show.
     */
    private fun pickMedia(video: Boolean, title: String, result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", "Already picking.", null)
            return
        }
        val content = Intent(Intent.ACTION_GET_CONTENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(if (video) "video/*" else "image/*")
            .putExtra(Intent.EXTRA_MIME_TYPES, if (video) VIDEO_TYPES else IMAGE_TYPES)
            .putExtra(Intent.EXTRA_LOCAL_ONLY, false)
        try {
            pendingPick = result
            startActivityForResult(Intent.createChooser(content, title), PICK_MEDIA_REQUEST)
        } catch (_: ActivityNotFoundException) {
            pendingPick = null
            result.error("no_app", "No app on this phone can pick files.", null)
        }
    }

    /** Copies what was picked into the app's cache, off the main thread. */
    private fun finishPick(uri: Uri?) {
        val result = pendingPick ?: return
        pendingPick = null
        if (uri == null) {
            result.success(null)
            return
        }
        io.execute {
            try {
                val type = contentResolver.getType(uri)
                val ext = type?.let { MimeTypeMap.getSingleton().getExtensionFromMimeType(it) }
                val dir = File(cacheDir, "picked").apply { mkdirs() }
                // Keep the cache small: only the latest few picks.
                dir.listFiles()?.sortedBy { it.lastModified() }?.dropLast(3)?.forEach { it.delete() }
                val file = File(dir, "pick_${System.currentTimeMillis()}${if (ext == null) "" else ".$ext"}")
                val input = contentResolver.openInputStream(uri)
                    ?: throw IllegalStateException("Can't open $uri")
                input.use { from -> file.outputStream().use { to -> from.copyTo(to) } }
                main.post { result.success(mapOf("path" to file.path, "type" to type)) }
            } catch (e: Exception) {
                main.post { result.error("unreadable", e.message, null) }
            }
        }
    }

    private fun installedWhatsApp(): String? = WHATSAPP_PACKAGES.firstOrNull {
        try {
            packageManager.getPackageInfo(it, 0)
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }

    /**
     * WhatsApp's own check, the same one its sample app uses. A pack counts
     * as added if either WhatsApp or WhatsApp Business has it.
     */
    private fun isAdded(id: String): Boolean = WHATSAPP_PACKAGES.any { app ->
        val uri = Uri.Builder()
            .scheme("content")
            .authority("$app.provider.sticker_whitelist_check")
            .appendPath("is_whitelisted")
            .appendQueryParameter("authority", StickerContentProvider.authority(this))
            .appendQueryParameter("identifier", id)
            .build()
        try {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                cursor.moveToFirst() &&
                    cursor.getInt(cursor.getColumnIndexOrThrow("result")) == 1
            } ?: false
        } catch (_: Exception) {
            // Not installed, or an old WhatsApp without the check.
            false
        }
    }

    private fun addPack(id: String, name: String, result: MethodChannel.Result) {
        if (pendingAdd != null) {
            result.error("busy", "Already waiting for WhatsApp.", null)
            return
        }
        val whatsApp = installedWhatsApp()
        if (whatsApp == null) {
            result.error("not_installed", "WhatsApp isn't installed on this phone.", null)
            return
        }
        val intent = Intent(ENABLE_STICKER_PACK)
            .setPackage(whatsApp)
            .putExtra("sticker_pack_id", id)
            .putExtra("sticker_pack_authority", StickerContentProvider.authority(this))
            .putExtra("sticker_pack_name", name)
        try {
            pendingAdd = result
            startActivityForResult(intent, ADD_PACK_REQUEST)
        } catch (_: ActivityNotFoundException) {
            pendingAdd = null
            result.error("not_supported", "This WhatsApp version can't add sticker packs. Update WhatsApp and try again.", null)
        }
    }

    // FlutterActivity is not a ComponentActivity, so the Activity Result API isn't available.
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PICK_MEDIA_REQUEST) {
            finishPick(if (resultCode == Activity.RESULT_OK) data?.data else null)
            return
        }
        if (requestCode != ADD_PACK_REQUEST) return
        val result = pendingAdd ?: return
        pendingAdd = null
        val validationError = data?.getStringExtra("validation_error")
        when {
            resultCode == Activity.RESULT_OK -> result.success("added")
            validationError != null -> result.error("rejected", validationError, null)
            else -> result.success("cancelled")
        }
    }

    override fun onDestroy() {
        // Never leave the Dart side waiting on a result that can't arrive.
        pendingAdd?.success("cancelled")
        pendingAdd = null
        pendingPick?.success(null)
        pendingPick = null
        io.shutdown()
        super.onDestroy()
    }
}
