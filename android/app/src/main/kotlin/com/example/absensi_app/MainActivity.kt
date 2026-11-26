package com.example.absensi_app

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.absensi_app/apk_installer",
        ).setMethodCallHandler { call, result ->
            if (call.method != "installApk") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val apkPath = call.argument<String>("path")
            if (apkPath.isNullOrBlank()) {
                result.error("INVALID_APK_PATH", "APK path is missing.", null)
                return@setMethodCallHandler
            }

            val apkFile = File(apkPath)
            if (!apkFile.isFile) {
                result.error("APK_NOT_FOUND", "Downloaded APK was not found.", null)
                return@setMethodCallHandler
            }

            try {
                if (
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                    !packageManager.canRequestPackageInstalls()
                ) {
                    startActivity(
                        Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName"),
                        ),
                    )
                    result.success(false)
                    return@setMethodCallHandler
                }

                val apkUri = FileProvider.getUriForFile(
                    this,
                    "$packageName.ota_update_provider",
                    apkFile,
                )
                val installIntent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                    setDataAndType(apkUri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(installIntent)
                result.success(true)
            } catch (error: Exception) {
                result.error(
                    "INSTALLER_LAUNCH_FAILED",
                    error.message ?: "Android installer could not be opened.",
                    null,
                )
            }
        }
    }
}
