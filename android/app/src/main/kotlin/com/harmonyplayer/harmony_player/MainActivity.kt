package com.harmonyplayer.harmony_player

import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.InputStream

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Exposes bounded reads of media bytes (for embedded lyrics/tags) to
        // Dart. The Dart side requests only the byte ranges it needs, so large
        // files are never read into memory whole.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.harmonyplayer.harmony_player/media",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "readFile" -> {
                    val uri = call.argument<String>("uri")
                    val start = call.argument<Int>("start") ?: 0
                    val length = call.argument<Int>("length")
                    if (uri.isNullOrEmpty()) {
                        result.error("badArgs", "uri is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val stream = openStream(uri)
                        if (stream == null) {
                            result.error("notFound", "File not found: $uri", null)
                        } else {
                            stream.use {
                                if (start > 0) {
                                    val skipped = it.skip(start.toLong())
                                    if (skipped < start.toLong()) {
                                        result.success(ByteArray(0))
                                        return@setMethodCallHandler
                                    }
                                }
                                val bytes = if (length != null) {
                                    it.readNBytes(length)
                                } else {
                                    it.readBytes()
                                }
                                result.success(bytes)
                            }
                        }
                    } catch (e: Exception) {
                        result.error("readFailed", e.message, null)
                    }
                }
                "delete" -> {
                    // Deletes the given media items. MediaStore content:// URIs
                    // are removed through the ContentResolver; plain paths are
                    // removed from the filesystem. Items the OS refuses to
                    // delete (e.g. files owned by another app on Android 11+)
                    // are simply skipped and reflected in the returned count.
                    val uris = call.argument<List<String>>("uris").orEmpty()
                    var deleted = 0
                    for (value in uris) {
                        try {
                            val uri = Uri.parse(value)
                            deleted += when (uri.scheme) {
                                "content" -> if (contentResolver.delete(uri, null, null) > 0) 1 else 0
                                "file" -> {
                                    val file = File(uri.path ?: "")
                                    if (file.exists() && file.delete()) 1 else 0
                                }
                                null -> {
                                    val file = File(value)
                                    if (file.exists() && file.delete()) 1 else 0
                                }
                                else -> 0
                            }
                        } catch (_: Exception) {
                            // Keep going so a single protected file does not
                            // abort a multi-selection delete.
                        }
                    }
                    result.success(deleted)
                }
                "share" -> {
                    // Shares one or more audio files with the system share
                    // sheet. MediaStore URIs are passed through with a read
                    // permission grant; filesystem paths go through a
                    // FileProvider so no raw file:// URI is exposed.
                    val uris = call.argument<List<String>>("uris")
                        .orEmpty()
                        .mapNotNull { shareUri(it) }
                    if (uris.isEmpty()) {
                        result.error("badArgs", "No shareable files", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = if (uris.size == 1) {
                            Intent(Intent.ACTION_SEND).apply {
                                putExtra(Intent.EXTRA_STREAM, uris.first())
                            }
                        } else {
                            Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                                putParcelableArrayListExtra(Intent.EXTRA_STREAM, ArrayList(uris))
                            }
                        }
                        intent.type = "audio/*"
                        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        packageManager.queryIntentActivities(intent, 0).forEach { info ->
                            uris.forEach { uri ->
                                grantUriPermission(
                                    info.activityInfo.packageName,
                                    uri,
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                                )
                            }
                        }
                        startActivity(Intent.createChooser(intent, "Share music"))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("shareFailed", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun shareUri(value: String): Uri? {
        return when {
            value.startsWith("content://") -> Uri.parse(value)
            value.startsWith("file://") -> {
                val path = Uri.parse(value).path ?: return null
                fileProviderUri(File(path))
            }
            value.isEmpty() -> null
            else -> fileProviderUri(File(value))
        }
    }

    private fun fileProviderUri(file: File): Uri? {
        if (!file.exists()) return null
        return FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
    }

    private fun openStream(uri: String): InputStream? {
        return if (uri.startsWith("content://")) {
            contentResolver.openInputStream(Uri.parse(uri))
        } else {
            val path = if (uri.startsWith("file://")) {
                Uri.parse(uri).path ?: return null
            } else {
                uri
            }
            val file = java.io.File(path)
            if (!file.exists()) return null
            FileInputStream(file)
        }
    }
}
