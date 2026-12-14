package com.scorethis.app

import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val APP_INFO_CHANNEL = "com.scorethis.app/app_info"
        private const val PLAY_STORE_PACKAGE = "com.android.vending"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_INFO_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "getAppInfo") {
                try {
                    val pm = packageManager
                    val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        pm.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
                    } else {
                        @Suppress("DEPRECATION")
                        pm.getPackageInfo(packageName, 0)
                    }
                    val versionName = pkgInfo.versionName ?: "0.2.0"
                    val buildNumber = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        pkgInfo.longVersionCode.toInt()
                    } else {
                        @Suppress("DEPRECATION")
                        pkgInfo.versionCode
                    }
                    val installerPackage = try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            pm.getInstallSourceInfo(packageName).installingPackageName
                        } else {
                            @Suppress("DEPRECATION")
                            pm.getInstallerPackageName(packageName)
                        }
                    } catch (_: Exception) {
                        null
                    }
                    val installSource = if (installerPackage == PLAY_STORE_PACKAGE) {
                        "play_store"
                    } else {
                        "website"
                    }
                    result.success(
                        mapOf(
                            "versionName" to versionName,
                            "buildNumber" to buildNumber,
                            "installerPackage" to installerPackage,
                            "installSource" to installSource
                        )
                    )
                } catch (e: Exception) {
                    result.error("APP_INFO_ERROR", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
