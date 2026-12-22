package com.mahdi.peely

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.UriMatcher
import android.content.res.AssetFileDescriptor
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import org.json.JSONObject
import java.io.File
import java.io.FileNotFoundException

/**
 * Serves sticker packs to WhatsApp, following the contract in WhatsApp's
 * official sample (github.com/WhatsApp/stickers). Packs are written by the
 * Flutter side (PackRepository) to filesDir/stickers; this class only reads.
 * The manifest guards it with WhatsApp's signature permission, so only
 * WhatsApp can query it.
 */
class StickerContentProvider : ContentProvider() {

    companion object {
        private const val METADATA = "metadata"
        private const val STICKERS = "stickers"
        private const val STICKERS_ASSET = "stickers_asset"

        private const val ALL_PACKS = 1
        private const val ONE_PACK = 2
        private const val PACK_STICKERS = 3
        private const val STICKER_FILE = 4

        private const val PUBLISHER = "Peely"
        private val SAFE_NAME = Regex("^[A-Za-z0-9_.-]+$")

        fun authority(context: Context) = "${context.packageName}.stickercontentprovider"

        /** Must match the folder main.dart gives PackRepository. */
        fun packsRoot(context: Context) = File(context.filesDir, "stickers")
    }

    private lateinit var matcher: UriMatcher
    private lateinit var authority: String

    override fun onCreate(): Boolean {
        val context = requireNotNull(context)
        authority = authority(context)
        matcher = UriMatcher(UriMatcher.NO_MATCH).apply {
            addURI(authority, METADATA, ALL_PACKS)
            addURI(authority, "$METADATA/*", ONE_PACK)
            addURI(authority, "$STICKERS/*", PACK_STICKERS)
            addURI(authority, "$STICKERS_ASSET/*/*", STICKER_FILE)
        }
        return true
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor = when (matcher.match(uri)) {
        ALL_PACKS -> packsCursor(readyPacks(), uri)
        ONE_PACK -> packsCursor(readyPacks().filter { it.id == uri.lastPathSegment }, uri)
        PACK_STICKERS -> stickersCursor(uri)
        else -> throw IllegalArgumentException("Unknown URI: $uri")
    }

    override fun openAssetFile(uri: Uri, mode: String): AssetFileDescriptor {
        if (matcher.match(uri) != STICKER_FILE) throw FileNotFoundException("Unknown URI: $uri")
        val segments = uri.pathSegments
        val packId = segments[segments.size - 2]
        val fileName = segments.last()
        val pack = readPacks().firstOrNull { it.id == packId }
            ?: throw FileNotFoundException("No pack $packId")
        // Only serve files the pack lists; never build a path from raw input.
        val allowed = pack.stickers.flatMap { listOfNotNull(it.fileName, it.sound) } + "tray.png"
        if (!SAFE_NAME.matches(fileName) || fileName !in allowed) {
            throw FileNotFoundException("Not part of pack $packId: $fileName")
        }
        val file = File(File(packsRoot(requireNotNull(context)), packId), fileName)
        val descriptor = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
        return AssetFileDescriptor(descriptor, 0, AssetFileDescriptor.UNKNOWN_LENGTH)
    }

    override fun getType(uri: Uri): String = when (matcher.match(uri)) {
        ALL_PACKS -> "vnd.android.cursor.dir/vnd.$authority.$METADATA"
        ONE_PACK -> "vnd.android.cursor.item/vnd.$authority.$METADATA"
        PACK_STICKERS -> "vnd.android.cursor.dir/vnd.$authority.$STICKERS"
        STICKER_FILE -> when (uri.lastPathSegment?.substringAfterLast('.')) {
            "png" -> "image/png"
            "opus" -> "audio/ogg"
            "m4a" -> "audio/mp4"
            else -> "image/webp"
        }
        else -> throw IllegalArgumentException("Unknown URI: $uri")
    }

    private fun packsCursor(packs: List<Pack>, uri: Uri): Cursor {
        val cursor = MatrixCursor(
            arrayOf(
                "sticker_pack_identifier",
                "sticker_pack_name",
                "sticker_pack_publisher",
                "sticker_pack_icon",
                "android_play_store_link",
                "ios_app_download_link",
                "sticker_pack_publisher_email",
                "sticker_pack_publisher_website",
                "sticker_pack_privacy_policy_website",
                "sticker_pack_license_agreement_website",
                "image_data_version",
                "whatsapp_will_not_cache_stickers",
                "animated_sticker_pack",
            )
        )
        for (pack in packs) {
            cursor.addRow(
                arrayOf<Any>(
                    pack.id, pack.name, PUBLISHER, "tray.png",
                    "", "", "", "", "", "",
                    pack.imageDataVersion.toString(),
                    0,
                    if (pack.animated) 1 else 0,
                )
            )
        }
        cursor.setNotificationUri(requireNotNull(context).contentResolver, uri)
        return cursor
    }

    private fun stickersCursor(uri: Uri): Cursor {
        // sticker_sound_file_name: WhatsApp 2.26.48.10+ plays it when the
        // sticker is tapped; older versions ignore the column. Empty = silent.
        val cursor = MatrixCursor(
            arrayOf(
                "sticker_file_name",
                "sticker_emoji",
                "sticker_accessibility_text",
                "sticker_sound_file_name",
            )
        )
        readPacks().firstOrNull { it.id == uri.lastPathSegment }?.stickers?.forEach {
            cursor.addRow(arrayOf<Any>(it.fileName, it.emojis.joinToString(","), "", it.sound ?: ""))
        }
        cursor.setNotificationUri(requireNotNull(context).contentResolver, uri)
        return cursor
    }

    /** Only packs WhatsApp will accept: 3–30 stickers and a tray icon. */
    private fun readyPacks(): List<Pack> {
        val root = packsRoot(requireNotNull(context))
        return readPacks().filter {
            it.stickers.size in 3..30 && File(File(root, it.id), "tray.png").exists()
        }
    }

    /**
     * Re-read on every call: the Flutter side may have changed packs since.
     * An unreadable index means "no packs", never a crash inside WhatsApp's query.
     */
    private fun readPacks(): List<Pack> {
        val index = File(packsRoot(requireNotNull(context)), "packs.json")
        if (!index.exists()) return emptyList()
        return try {
            parsePacks(index.readText())
        } catch (e: org.json.JSONException) {
            android.util.Log.w("StickerProvider", "packs.json unreadable", e)
            emptyList()
        }
    }

    private fun parsePacks(text: String): List<Pack> {
        val packs = JSONObject(text).getJSONArray("packs")
        return (0 until packs.length()).map { i ->
            val json = packs.getJSONObject(i)
            val stickers = json.getJSONArray("stickers")
            Pack(
                id = json.getString("id"),
                name = json.getString("name"),
                animated = json.optString("kind") == "animated",
                imageDataVersion = json.getInt("imageDataVersion"),
                stickers = (0 until stickers.length()).map { j ->
                    val s = stickers.getJSONObject(j)
                    val emojis = s.getJSONArray("emojis")
                    val sound = s.optString("sound", "").takeIf { SAFE_NAME.matches(it) }
                    Sticker(
                        fileName = "${s.getString("id")}.webp",
                        emojis = (0 until emojis.length()).map { emojis.getString(it) },
                        sound = sound,
                    )
                },
            )
        }
    }

    private data class Pack(
        val id: String,
        val name: String,
        val animated: Boolean,
        val imageDataVersion: Int,
        val stickers: List<Sticker>,
    )

    private data class Sticker(val fileName: String, val emojis: List<String>, val sound: String?)

    override fun insert(uri: Uri, values: ContentValues?): Uri =
        throw UnsupportedOperationException("Read-only")

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = throw UnsupportedOperationException("Read-only")

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int =
        throw UnsupportedOperationException("Read-only")
}
