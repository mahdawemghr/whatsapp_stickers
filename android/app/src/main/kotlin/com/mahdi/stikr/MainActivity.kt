package com.mahdi.stikr

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private companion object {
        const val CHANNEL = "stikr/whatsapp"
        const val ADD_PACK_REQUEST = 4201
        const val ENABLE_STICKER_PACK = "com.whatsapp.intent.action.ENABLE_STICKER_PACK"
        val WHATSAPP_PACKAGES = listOf("com.whatsapp", "com.whatsapp.w4b")
    }

    /** The Flutter call waiting for WhatsApp to answer. */
    private var pendingAdd: MethodChannel.Result? = null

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
        super.onDestroy()
    }
}
