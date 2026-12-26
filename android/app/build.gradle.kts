plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from the environment only (.github/workflows/release-apk.yml fills it
// from GitHub Secrets); nothing about the key lives in the repository. When any value is
// missing, as on a developer's machine, the release build is signed with the debug key.
val releaseSigning =
    listOf(
        "ANDROID_KEYSTORE_PATH",
        "ANDROID_KEYSTORE_PASSWORD",
        "ANDROID_KEY_ALIAS",
        "ANDROID_KEY_PASSWORD",
    ).associateWith { System.getenv(it).orEmpty() }
val hasReleaseSigning = releaseSigning.values.none { it.isBlank() }

// The processors passed to `flutter build --target-platform`. Flutter applies them to its own
// libraries only; without this, ML Kit's are still packed for every processor (28 MB more).
val targetAbis =
    (findProperty("target-platform") as String?)
        .orEmpty()
        .split(",")
        .mapNotNull {
            mapOf(
                "android-arm" to "armeabi-v7a",
                "android-arm64" to "arm64-v8a",
                "android-x64" to "x86_64",
            )[it.trim()]
        }
val splitPerAbi = findProperty("split-per-abi")?.toString().toBoolean()

android {
    namespace = "com.dentalwarehouse.dental_warehouse"
    // Pinned above flutter.compileSdkVersion (36 in Flutter 3.50.2): permission_handler_android
    // 14.2.1 is compiled against API 37 and requires the app to compile against 37 or later.
    // This only chooses the SDK we build with; minSdk and targetSdk stay on Flutter's defaults.
    // Go back to flutter.compileSdkVersion once Flutter's default is 37 or higher.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.dentalwarehouse.dental_warehouse"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Splits and filters cannot be combined.
        if (targetAbis.isNotEmpty() && !splitPerAbi) {
            ndk {
                abiFilters.clear()
                abiFilters.addAll(targetAbis)
            }
        }
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseSigning.getValue("ANDROID_KEYSTORE_PATH"))
                storePassword = releaseSigning.getValue("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = releaseSigning.getValue("ANDROID_KEY_ALIAS")
                keyPassword = releaseSigning.getValue("ANDROID_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseSigning) "release" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
