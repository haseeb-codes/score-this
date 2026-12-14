plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.scorethis.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.scorethis.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

tasks.register("exportScoreItReleaseApks") {
    val flutterApkDir = layout.buildDirectory.dir("outputs/flutter-apk")
    doLast {
        val dir = flutterApkDir.get().asFile
        if (!dir.exists()) return@doLast
        val universalApk = dir.resolve("app-release.apk")
        if (universalApk.exists()) {
            universalApk.copyTo(dir.resolve("score-it.apk"), overwrite = true)
        }
        dir.listFiles()?.forEach { file ->
            val match = Regex("^app-(.+)-release\\.apk$").matchEntire(file.name)
            if (match != null) {
                val abi = match.groupValues[1]
                file.copyTo(dir.resolve("score-it-$abi.apk"), overwrite = true)
            }
        }
    }
}

tasks.configureEach {
    if (name == "assembleRelease") {
        finalizedBy("exportScoreItReleaseApks")
    }
}
