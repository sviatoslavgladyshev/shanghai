import java.util.Properties

val keyProperties = Properties()
val keyPropertiesFile = rootProject.file("key.properties")
if (keyPropertiesFile.exists()) keyProperties.load(keyPropertiesFile.inputStream())

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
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

    signingConfigs {
        create("release") {
            keyAlias = keyProperties["keyAlias"] as String
            keyPassword = keyProperties["keyPassword"] as String
            storeFile = file(keyProperties["storeFile"] as String)
            storePassword = keyProperties["storePassword"] as String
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
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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

// The firebase_app_check plugin (pub package, currently 0.3.2+10) unconditionally bundles
// firebase-appcheck-safetynet -> play-services-safetynet as a native Android dependency,
// even though this app only ever activates AndroidProvider.playIntegrity/.debug
// (see lib/services/firebase_app_check_service.dart) and never the SafetyNet provider.
// Google Play Console flags any shipped play-services-safetynet as deprecated/critical.
// The plugin removed SafetyNet starting with its 0.4.0 release, but that requires
// firebase_core ^4.0.0, a breaking major upgrade of the whole Firebase suite. Since the
// SafetyNet code path is unreachable in this app, exclude the artifact from this module's
// own resolved configurations so it is not packaged into the shipped APK/AAB.
configurations.all {
    exclude(group = "com.google.firebase", module = "firebase-appcheck-safetynet")
    exclude(group = "com.google.android.gms", module = "play-services-safetynet")
}
