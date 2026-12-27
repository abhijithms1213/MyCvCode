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
        if (call.method in listOf("list", "open", "rename", "delete")) {
            manage(call, result)
            return
        }
        if (call.method != "save") {
            result.notImplemented()
            return
        }
        val name = call.argument<String>("filename")
        val bytes = call.argument<ByteArray>("pdf")
        val choice = call.argument<String>("choice")
        val expectedId = call.argument<String>("existingId")
        val expectedBackup = call.argument<String>("backupName")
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
                    save(name, bytes, choice, expectedId, expectedBackup, result)
                } else {
                    result.error("permission", "Storage permission denied", null)
                }
            }
            activity.requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), 4732)
            return
        }
        save(name, bytes, choice, expectedId, expectedBackup, result)
    }

    fun onPermissionResult(requestCode: Int) {
        if (requestCode != 4732) return
        val resume = pending
        pending = null
        resume?.invoke()
    }

    private fun manage(call: MethodCall, result: MethodChannel.Result) {
        thread {
            try {
                val resolver = activity.contentResolver
                val entries = pdfEntries()
                val folder = downloadsFolder()
                if (call.method == "list") {
                    activity.runOnUiThread { result.success(entries.sortedByDescending { it["modified"] as Long }) }
                    return@thread
                }
                val entry = entries.first { it["id"] == call.argument<String>("id") }
                val file = File(folder, entry["name"] as String)
                val uri = if (Build.VERSION.SDK_INT >= 29) android.net.Uri.parse(entry["id"] as String)
                    else androidx.core.content.FileProvider.getUriForFile(activity, "${activity.packageName}.gmail", file)
                when (call.method) {
                    "open" -> {
                        activity.runOnUiThread {
                            try {
                                activity.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW).apply {
                                    setDataAndType(uri, "application/pdf")
                                    addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                })
                                result.success(null)
                            } catch (e: Exception) { result.error("open", "No PDF viewer available. Install a PDF viewer and try again.", null) }
                        }
                        return@thread
                    }
                    "rename" -> {
                        val name = requireNotNull(call.argument<String>("name")).trim()
                        require(name.isNotEmpty() && name == File(name).name && name.endsWith(".pdf", true) && !name.contains('\\'))
                        require(entries.none { it["name"] == name && it["id"] != entry["id"] }) { "A PDF with that name already exists." }
                        if (Build.VERSION.SDK_INT >= 29) {
                            check(resolver.update(uri, ContentValues().apply { put("_display_name", name) }, null, null) == 1)
                        } else { check(file.renameTo(File(folder, name))) }
                    }
                    "delete" -> {
                        if (Build.VERSION.SDK_INT >= 29) check(resolver.delete(uri, null, null) == 1)
                        else check(file.delete())
                    }
                }
                activity.runOnUiThread { result.success(null) }
            } catch (e: Exception) {
                activity.runOnUiThread { result.error("files", "Could not access or update this PDF. ${e.message ?: ""}", null) }
            }
        }
    }

    private fun downloadsFolder() =
        File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "MyCvCode")

    private fun pdfEntries(): List<Map<String, Any>> {
        val resolver = activity.contentResolver
        val entries = mutableListOf<Map<String, Any>>()
        val folder = downloadsFolder()
        if (Build.VERSION.SDK_INT >= 29) {
            resolver.query(MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                arrayOf("_id", "_display_name", "date_modified"),
                "relative_path = ? AND is_pending = 0",
                arrayOf("${Environment.DIRECTORY_DOWNLOADS}/MyCvCode/"), "date_modified DESC")?.use { cursor ->
                while (cursor.moveToNext()) {
                    val name = cursor.getString(1)
                    if (name.endsWith(".pdf", true)) entries.add(mapOf(
                        "id" to android.content.ContentUris.withAppendedId(MediaStore.Downloads.EXTERNAL_CONTENT_URI, cursor.getLong(0)).toString(),
                        "name" to name, "modified" to cursor.getLong(2) * 1000))
                }
            }
        } else {
            folder.listFiles()?.filter { it.isFile && it.extension.equals("pdf", true) }?.forEach {
                entries.add(mapOf("id" to it.name, "name" to it.name, "modified" to it.lastModified()))
            }
        }
        return entries
    }

    @Synchronized
    private fun saveWithConflict(name: String, bytes: ByteArray, choice: String?, expectedId: String?, expectedBackup: String?): String {
        val entries = pdfEntries()
        val existing = entries.firstOrNull { (it["name"] as String).equals(name, true) }
        fun write() = if (Build.VERSION.SDK_INT >= 29) insertDownload(name, bytes) else writeLegacy(name, bytes)
        if (existing == null) return write()
        val id = existing["id"] as String
        val oldName = existing["name"] as String
        val stem = name.dropLast(4)
        val pattern = Regex("^${Regex.escape(stem)}(?: |_)\\((\\d+)\\)\\.pdf$", RegexOption.IGNORE_CASE)
        val count = entries.mapNotNull {
            pattern.matchEntire(it["name"] as String)?.groupValues?.get(1)?.toIntOrNull()
        }.maxOrNull()?.plus(1) ?: 1
        val backup = "$stem ($count).pdf"
        if (expectedId != id || choice !in listOf("overwrite", "swap", "numbered") ||
            (choice != "overwrite" && expectedBackup != backup)) throw NameConflict(id, backup)
        if (choice == "numbered") {
            return if (Build.VERSION.SDK_INT >= 29) insertDownload(backup, bytes)
            else writeLegacy(backup, bytes)
        }
        val resolver = activity.contentResolver
        val uri = android.net.Uri.parse(id)
        fun rename(from: String, to: String) {
            if (Build.VERSION.SDK_INT >= 29) {
                check(resolver.update(uri, ContentValues().apply { put("_display_name", to) }, null, null) == 1)
            } else {
                check(File(downloadsFolder(), from).renameTo(File(downloadsFolder(), to)))
            }
        }

        rename(oldName, backup)
        val saved = try {
            write()
        } catch (error: Exception) {
            runCatching { rename(backup, oldName) }
            throw error
        }
        if (choice == "overwrite" && saved == name) {
            if (Build.VERSION.SDK_INT >= 29) check(resolver.delete(uri, null, null) == 1)
            else check(File(downloadsFolder(), backup).delete())
        }
        return saved
    }

    private class NameConflict(val id: String, val backup: String) : Exception()

    private fun save(name: String, bytes: ByteArray, choice: String?, expectedId: String?, expectedBackup: String?, result: MethodChannel.Result) {
        thread {
            try {
                val saved = saveWithConflict(name, bytes, choice, expectedId, expectedBackup)
                activity.runOnUiThread { result.success(saved) }
            } catch (e: NameConflict) {
                activity.runOnUiThread { result.error("name_conflict", "PDF already exists", mapOf("id" to e.id, "backupName" to e.backup)) }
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
