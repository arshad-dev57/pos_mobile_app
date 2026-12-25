package com.example.bisonstechs_pos_mobile

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pos/invoice").setMethodCallHandler { call, result ->
            if (call.method != "whatsapp") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                val root = File(cacheDir, "shared-invoices").canonicalFile
                val file = File(call.argument<String>("path") ?: "").canonicalFile
                require(file.parentFile?.parentFile == root && file.extension == "pdf" && file.isFile)
                val uri = FileProvider.getUriForFile(this, "$packageName.invoices", file)
                val phone = call.argument<String>("phone").orEmpty()
                val intent = Intent(Intent.ACTION_SEND).apply {
                    type = "application/pdf"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    clipData = ClipData.newUri(contentResolver, file.name, uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    // Some WhatsApp versions still ask the user to choose a contact.
                    if (phone.matches(Regex("[1-9][0-9]{6,14}"))) {
                        putExtra("jid", "$phone@s.whatsapp.net")
                    }
                }
                for (pkg in listOf("com.whatsapp", "com.whatsapp.w4b")) {
                    try {
                        startActivity(intent.setPackage(pkg))
                        result.success(true)
                        return@setMethodCallHandler
                    } catch (_: ActivityNotFoundException) {
                        continue
                    }
                }
                result.success(false)
            } catch (error: Exception) {
                result.error("invoice_share", "Unable to open WhatsApp", null)
            }
        }
    }
}
