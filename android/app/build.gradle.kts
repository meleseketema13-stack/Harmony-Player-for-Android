plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.harmonyplayer.harmony_player"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.harmonyplayer.harmony_player"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Android 9 / API 28 baseline. API 28+ requires the FOREGROUND_SERVICE
        // runtime permission family to be declared in AndroidManifest.xml, and
        // API 34+ additionally requires FOREGROUND_SERVICE_MEDIA_PLAYBACK for
        // media-playback foreground services used by audio_service.
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        // Driven by the `version:` field in pubspec.yaml so the Android app
        // version can never drift from the Flutter package version.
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

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // FileProvider is used by MainActivity to share local audio files.
    implementation("androidx.core:core-ktx:1.13.1")
}

flutter {
    source = "../.."
}
