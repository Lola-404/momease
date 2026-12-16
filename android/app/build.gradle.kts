
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.parcelize")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.example.momease"

    // Required by flutter_local_notifications and AndroidX Core 1.19.0
    compileSdk = 37

    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.momease"

        // Samsung Health Data SDK requires Android 10.
        minSdk = 29

        // Keep Flutter's existing runtime target.
        targetSdk = flutter.targetSdkVersion

        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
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
    // Samsung Health Data SDK 1.1.0
    implementation(files("libs/samsung-health-data-api-1.1.0.aar"))

    // Samsung Health Gson dependency
    implementation("com.google.code.gson:gson:2.11.0")

    // Local notification desugaring
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
