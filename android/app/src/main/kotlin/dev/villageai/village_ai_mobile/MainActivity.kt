package dev.villageai.village_ai_mobile

import android.app.Activity
import android.app.ActivityManager
import android.content.ComponentCallbacks2
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.StatFs
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "dev.villageai/device"
    private val pickGgufRequestCode = 9412
    private var deviceChannel: MethodChannel? = null
    private var pendingImportResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        deviceChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getDeviceProfile" -> result.success(readDeviceProfile())
                "getThermalStatus" -> result.success(readThermalStatus())
                "pickAndImportGguf" -> launchGgufPicker(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun readDeviceProfile(): Map<String, Any> {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am.getMemoryInfo(memInfo)

        val stat = StatFs(filesDir.absolutePath)
        val totalRamMb = (memInfo.totalMem / (1024L * 1024L)).toInt()
        val availRamMb = (memInfo.availMem / (1024L * 1024L)).toInt()
        val freeStorageMb = (stat.availableBytes / (1024L * 1024L)).toInt()
        val totalStorageMb = (stat.totalBytes / (1024L * 1024L)).toInt()

        return mapOf(
            "totalRamMb" to totalRamMb,
            "availableRamMb" to availRamMb,
            "lowMemory" to memInfo.lowMemory,
            "freeStorageMb" to freeStorageMb,
            "totalStorageMb" to totalStorageMb,
            "cpuCores" to Runtime.getRuntime().availableProcessors(),
            "abi" to (Build.SUPPORTED_ABIS.firstOrNull() ?: "unknown"),
            "deviceModel" to "${Build.MANUFACTURER} ${Build.MODEL}".trim(),
            "androidVersion" to Build.VERSION.RELEASE,
            "thermalStatus" to readThermalStatus(),
        )
    }

    private fun readThermalStatus(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.currentThermalStatus
        } else {
            0
        }
    }

    private fun launchGgufPicker(result: MethodChannel.Result) {
        if (pendingImportResult != null) {
            result.error("BUSY", "File picker is already open", null)
            return
        }
        pendingImportResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, pickGgufRequestCode)
        } catch (e: Exception) {
            pendingImportResult = null
            result.error("PICKER_ERROR", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickGgufRequestCode) return
        val callback = pendingImportResult ?: return
        pendingImportResult = null

        val uri: Uri? = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            callback.success(null)
            return
        }

        Thread {
            try {
                val rawName = queryDisplayName(uri) ?: "custom_model.gguf"
                val safeName = rawName.replace(Regex("[^A-Za-z0-9._-]"), "_")
                val finalName = if (safeName.lowercase().endsWith(".gguf")) safeName else "$safeName.gguf"
                val importDir = File(filesDir, "models/imported").apply { mkdirs() }
                val dest = File(importDir, finalName)
                val tmp = File(importDir, "$finalName.part")

                contentResolver.openInputStream(uri)?.use { input ->
                    val magic = ByteArray(4)
                    val read = input.read(magic)
                    val isGguf = read == 4 &&
                        magic[0] == 'G'.code.toByte() &&
                        magic[1] == 'G'.code.toByte() &&
                        magic[2] == 'U'.code.toByte() &&
                        magic[3] == 'F'.code.toByte()
                    if (!isGguf) {
                        runOnUiThread {
                            callback.error("INVALID_GGUF", "Selected file is not a valid GGUF model.", null)
                        }
                        return@Thread
                    }
                    FileOutputStream(tmp).use { out ->
                        out.write(magic, 0, read)
                        val buf = ByteArray(64 * 1024)
                        while (true) {
                            val n = input.read(buf)
                            if (n <= 0) break
                            out.write(buf, 0, n)
                        }
                        out.flush()
                    }
                } ?: run {
                    runOnUiThread { callback.error("READ_ERROR", "Could not read selected file.", null) }
                    return@Thread
                }

                if (dest.exists()) dest.delete()
                tmp.renameTo(dest)
                val payload = mapOf(
                    "fileName" to finalName,
                    "path" to dest.absolutePath,
                    "sizeBytes" to dest.length(),
                )
                runOnUiThread { callback.success(payload) }
            } catch (e: Exception) {
                runOnUiThread { callback.error("IMPORT_ERROR", e.message, null) }
            }
        }.start()
    }

    private fun queryDisplayName(uri: Uri): String? {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) {
                val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) return c.getString(idx)
            }
        }
        return uri.lastPathSegment
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW) {
            runOnUiThread {
                deviceChannel?.invokeMethod("onMemoryPressure", mapOf("level" to level))
            }
        }
    }
}
