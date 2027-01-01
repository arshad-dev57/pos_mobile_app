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
                val paths = call.argument<List<String>>("paths")
                    ?: listOfNotNull(call.argument<String>("path"))
                val files = paths.map { File(it).canonicalFile }
                require(files.isNotEmpty())
                for (file in files) {
                    require(
                        file.parentFile?.parentFile == root &&
                            file.extension in listOf("pdf", "png") &&
                            file.isFile
                    )
                }
                val uris = files.map { FileProvider.getUriForFile(this, "$packageName.invoices", it) }
                val phone = call.argument<String>("phone").orEmpty()
                val image = files.first().extension == "png"
                val intent = if (uris.size > 1) {
                    Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                        putParcelableArrayListExtra(Intent.EXTRA_STREAM, ArrayList(uris))
                    }
                } else {
                    Intent(Intent.ACTION_SEND).apply {
                        putExtra(Intent.EXTRA_STREAM, uris.first())
                    }
                }
                val text = call.argument<String>("text").orEmpty()
                intent.apply {
                    type = if (image) "image/png" else "application/pdf"
                    if (text.isNotEmpty()) {
                        putExtra(Intent.EXTRA_TEXT, text)
                    }
                    clipData = ClipData.newUri(contentResolver, files.first().name, uris.first()).apply {
                        uris.drop(1).forEach { addItem(ClipData.Item(it)) }
                    }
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
