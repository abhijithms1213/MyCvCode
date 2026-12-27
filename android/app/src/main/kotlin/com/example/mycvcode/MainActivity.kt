package com.example.mycvcode

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import kotlin.concurrent.thread

class GmailFileProvider : FileProvider()

class MainActivity : FlutterActivity() {
    private val downloads by lazy { ResumeDownloads(this) }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        downloads.onPermissionResult(requestCode)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Buy me a coffee (Google Pay)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mycvcode/support")
            .setMethodCallHandler { call, result ->
                if (call.method != "openGooglePay") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val upi = call.argument<String>("upi")
                val amount = call.argument<String>("amount")
                if (upi.isNullOrBlank()) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                val uri = Uri.parse(
                    "upi://pay?pa=${Uri.encode(upi, "@")}" +
                        "&pn=${Uri.encode("Abhijith MS")}" +
                        "&am=${Uri.encode("${amount ?: "100"}.00")}" +
                        "&cu=INR" +
                        "&tn=${Uri.encode("Buy me a coffee")}"
                )
                val launch = Intent(Intent.ACTION_VIEW, uri)
                    .setPackage("com.google.android.apps.nbu.paisa.user")
                try {
                    startActivity(launch)
                    result.success(true)
                } catch (_: ActivityNotFoundException) {
                    result.success(false)
                } catch (_: SecurityException) {
                    result.success(false)
                }
            }

        // Resume downloads
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mycvcode/downloads")
            .setMethodCallHandler(downloads)

        // Gmail: feedback and resume attachment
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mycvcode/gmail")
            .setMethodCallHandler { call, result ->
                if (call.method == "feedback") {
                    val uri = Uri.parse(call.arguments as? String ?: "")
                    if (uri.scheme != "mailto") {
                        result.error("invalid", "Invalid feedback email", null)
                        return@setMethodCallHandler
                    }
                    val intent = Intent(Intent.ACTION_SENDTO, uri)
                        .setPackage("com.google.android.gm")
                    try {
                        startActivity(intent)
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        result.success(false)
                    } catch (_: SecurityException) {
                        result.success(false)
                    }
                    return@setMethodCallHandler
                }
                if (call.method != "compose") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                thread {
                    try {
                        val name = requireNotNull(call.argument<String>("filename"))
                        require(File(name).name == name && name.endsWith(".pdf"))
                        val root = File(cacheDir, "gmail")
                        // Keep recent attachments available while Gmail reads them.
                        val cutoff = System.currentTimeMillis() - 86400000L
                        root.listFiles()?.filter { it.lastModified() < cutoff }
                            ?.forEach { it.deleteRecursively() }
                        val dir = File(root, UUID.randomUUID().toString())
                        check(dir.mkdirs())
                        val file = File(dir, name)
                        file.writeBytes(requireNotNull(call.argument<ByteArray>("pdf")))
                        val uri = FileProvider.getUriForFile(this, "$packageName.gmail", file)
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            setPackage("com.google.android.gm")
                            // Start a separate compose task even if an older draft is open.
                            addFlags(Intent.FLAG_ACTIVITY_NEW_DOCUMENT or Intent.FLAG_ACTIVITY_MULTIPLE_TASK)
                            type = "application/pdf"
                            putExtra(Intent.EXTRA_EMAIL, arrayOf(requireNotNull(call.argument<String>("to"))))
                            putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject"))
                            putExtra(Intent.EXTRA_TEXT, call.argument<String>("body"))
                            putExtra(Intent.EXTRA_STREAM, uri)
                            clipData = ClipData.newRawUri(name, uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        runOnUiThread {
                            try {
                                startActivity(intent)
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("gmail", "Could not open Gmail", null)
                            }
                        }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("attachment", "Could not attach PDF", null) }
                    }
                }
            }
    }
}