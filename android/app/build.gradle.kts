import java.io.File
import java.net.URI

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseBuildRequested = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true)
}
val releaseApiBaseUrl = providers.environmentVariable("FILLBILL_API_BASE_URL").orNull
val releaseApplicationId = providers.environmentVariable("FILLBILL_ANDROID_APPLICATION_ID").orNull
val releaseKeystore = providers.environmentVariable("FILLBILL_ANDROID_KEYSTORE").orNull
val releaseStorePassword = providers.environmentVariable("FILLBILL_ANDROID_STORE_PASSWORD").orNull
val releaseKeyAlias = providers.environmentVariable("FILLBILL_ANDROID_KEY_ALIAS").orNull
val releaseKeyPassword = providers.environmentVariable("FILLBILL_ANDROID_KEY_PASSWORD").orNull
val signingValues = listOf(releaseKeystore, releaseStorePassword, releaseKeyAlias, releaseKeyPassword)

if (releaseBuildRequested) {
    val apiUri = releaseApiBaseUrl?.let { runCatching { URI(it) }.getOrNull() }
    check(
        apiUri != null &&
            apiUri.scheme == "https" &&
            !apiUri.host.isNullOrBlank() &&
            apiUri.path.trimEnd('/') == "/api/v1"
    ) {
        "Production release requires FILLBILL_API_BASE_URL to be HTTPS and end in /api/v1."
    }
    check(!releaseApplicationId.isNullOrBlank()) {
        "Set FILLBILL_ANDROID_APPLICATION_ID to the final unique Android package ID before building release."
    }
    check(Regex("^[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)+$").matches(releaseApplicationId!!)) {
        "FILLBILL_ANDROID_APPLICATION_ID must be a valid lowercase Android package ID."
    }
    check(releaseApplicationId != "com.xymetri.fillbill_mobile") {
        "The template application ID cannot be used for a production release."
    }
    check(signingValues.none { it.isNullOrBlank() }) {
        "Production release requires all four FILLBILL_ANDROID signing environment variables."
    }
    check(File(releaseKeystore!!).isFile) {
        "FILLBILL_ANDROID_KEYSTORE must point to an existing keystore file."
    }
}

android {
    namespace = "com.xymetri.fillbill_mobile"
    compileSdk = flutter.compileSdkVersion
    // ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Debug keeps the existing local package; release uses the final publisher-owned ID.
        applicationId = if (releaseBuildRequested) {
            releaseApplicationId!!
        } else {
            "com.xymetri.fillbill_mobile"
        }
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    check(signingValues.all { it.isNullOrBlank() } || signingValues.none { it.isNullOrBlank() }) {
        "Configure all four FILLBILL_ANDROID signing environment variables together."
    }
    val productionSigning = if (!releaseKeystore.isNullOrBlank()) {
        signingConfigs.create("production") {
            storeFile = file(releaseKeystore)
            storePassword = releaseStorePassword
            keyAlias = releaseKeyAlias
            keyPassword = releaseKeyPassword
        }
    } else {
        null
    }

    buildTypes {
        release {
            signingConfig = productionSigning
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
