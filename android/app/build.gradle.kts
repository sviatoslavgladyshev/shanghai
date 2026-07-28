import java.util.Properties

val keyProperties = Properties()
val keyPropertiesFile = rootProject.file("key.properties")
if (keyPropertiesFile.exists()) keyProperties.load(keyPropertiesFile.inputStream())

plugins {
    id("com.android.application")
    // Compiles the @Composable code in the Glance home-screen widget below.
    // Decoupled from AGP/Compose-UI version pairing since Kotlin 2.0 — the
    // plugin version just needs to match the Kotlin version above.
    id("org.jetbrains.kotlin.plugin.compose")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.ateno.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
    }

    // Release signing is optional for local debug builds. Require all four
    // values from key.properties only when assembling a signed release.
    val releaseKeyAlias = keyProperties["keyAlias"] as String?
    val releaseKeyPassword = keyProperties["keyPassword"] as String?
    val releaseStoreFile = keyProperties["storeFile"] as String?
    val releaseStorePassword = keyProperties["storePassword"] as String?
    val hasReleaseSigning =
        !releaseKeyAlias.isNullOrBlank() &&
            !releaseKeyPassword.isNullOrBlank() &&
            !releaseStoreFile.isNullOrBlank() &&
            !releaseStorePassword.isNullOrBlank()

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
            }
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.ateno.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appAuthRedirectScheme"] = "ateno"
    }

    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else if (keyPropertiesFile.exists()) {
                throw GradleException(
                    "android/key.properties is incomplete. Set keyAlias, keyPassword, storeFile, and storePassword for release builds.",
                )
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // Home-screen "Scan Room" widget UI only — no Material3/Compose-UI
    // dependency pulled in, to keep this addition lightweight.
    implementation("androidx.glance:glance-appwidget:1.1.1")
}
