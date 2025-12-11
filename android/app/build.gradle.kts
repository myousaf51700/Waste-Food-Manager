plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.waste_food_manager"
    compileSdk = flutter.compileSdkVersion
    // ✅ COMMENT OUT THIS LINE - NDK VERSION
    // ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }

    kotlinOptions {
        jvmTarget = "1.8"
    }

    defaultConfig {
        applicationId = "com.example.waste_food_manager"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // ✅ CORRECT Kotlin DSL syntax for manifest placeholders
        manifestPlaceholders += mapOf(
            "onesignal_app_id" to "864630d5-e19e-4e59-8036-126f9fbdd2cd",
            "onesignal_google_project_number" to "REMOTE"
        )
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

// ✅ CORRECT Kotlin DSL syntax for applying plugins
apply(plugin = "com.google.gms.google-services")