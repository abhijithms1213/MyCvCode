package com.example.mycvcode

import android.Manifest
import android.app.Activity
import android.content.ContentValues
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class ResumeDownloads(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var pending: (() -> Unit)? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "save") {
            result.notImplemented()
            return
        }
        val name = call.argument<String>("filename")
        val bytes = call.argument<ByteArray>("pdf")
        if (name == null || name != File(name).name || !name.endsWith(".pdf") ||
            bytes == null || bytes.isEmpty()) {
            result.error("invalid", "Invalid PDF or filename", null)
            return
        }
        if (Build.VERSION.SDK_INT < 29 &&
            activity.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
                PackageManager.PERMISSION_GRANTED) {
            if (pending != null) {
                result.error("busy", "Storage permission request pending", null)
                return
            }
            pending = {
                if (activity.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
                    PackageManager.PERMISSION_GRANTED) {
                    save(name, bytes, result)
                } else {
                    result.error("permission", "Storage permission denied", null)
                }
            }
            activity.requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), 4732)
            return
        }
        save(name, bytes, result)
    }

    fun onPermissionResult(requestCode: Int) {
        if (requestCode != 4732) return
        val resume = pending
        pending = null
        resume?.invoke()
    }

    private fun save(name: String, bytes: ByteArray, result: MethodChannel.Result) {
        thread {
            try {
                val saved = if (Build.VERSION.SDK_INT >= 29) {
                    insertDownload(name, bytes)
                } else {
                    writeLegacy(name, bytes)
                }
                activity.runOnUiThread { result.success(saved) }
            } catch (e: Exception) {
                activity.runOnUiThread { result.error("save", "Could not save PDF", null) }
            }
        }
    }

    @RequiresApi(29)
    private fun insertDownload(name: String, bytes: ByteArray): String {
        val resolver = activity.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
            put(MediaStore.MediaColumns.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/MyCvCode/")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        // A new row lets Android choose a unique filename for each version.
        val uri = checkNotNull(resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values))
        try {
            checkNotNull(resolver.openOutputStream(uri)).use { it.write(bytes) }
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            check(resolver.update(uri, values, null, null) == 1)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
        return runCatching {
            resolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)
                ?.use { if (it.moveToFirst()) it.getString(0) else null }
        }.getOrNull() ?: name
    }

    @Suppress("DEPRECATION")
    private fun writeLegacy(name: String, bytes: ByteArray): String {
        val downloads = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
        val dir = File(downloads, "MyCvCode")
        check(dir.mkdirs() || dir.isDirectory)
        var file = File(dir, name)
        var version = 1
        while (!file.createNewFile()) {
            file = File(dir, "${name.removeSuffix(".pdf")} (${version++}).pdf")
        }
        try {
            file.writeBytes(bytes)
        } catch (e: Exception) {
            file.delete()
            throw e
        }
        MediaScannerConnection.scanFile(activity, arrayOf(file.path), arrayOf("application/pdf"), null)
        return file.name
    }
}
