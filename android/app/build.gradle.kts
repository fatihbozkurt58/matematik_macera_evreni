import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android Gradle Plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

val uploadKeyProperties = rootProject.file("key.properties")
val uploadKey = Properties().apply {
    if (uploadKeyProperties.isFile) uploadKeyProperties.inputStream().use(::load)
}
val uploadKeyFile = uploadKey.getProperty("storeFile")?.let { rootProject.file(it) }
val hasUploadKey = uploadKeyFile?.isFile == true &&
    listOf("storePassword", "keyAlias", "keyPassword").all { !uploadKey.getProperty(it).isNullOrBlank() }

android {
    namespace = "com.fatihbozkurt.matematik"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.fatihbozkurt.matematik"
        minSdk = 29
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasUploadKey) {
            create("playUpload") {
                storeFile = uploadKeyFile
                storePassword = uploadKey.getProperty("storePassword")
                keyAlias = uploadKey.getProperty("keyAlias")
                keyPassword = uploadKey.getProperty("keyPassword")
            }
        }
    }

    flavorDimensions += "environment"
    productFlavors {
        create("dev") {
            dimension = "environment"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Matematik Macera Evreni")
        }
        create("staging") {
            dimension = "environment"
            applicationIdSuffix = ".staging"
            resValue("string", "app_name", "Matematik Macera Evreni Staging")
        }
        create("prod") {
            dimension = "environment"
            if (hasUploadKey) signingConfig = signingConfigs.getByName("playUpload")
            resValue("string", "app_name", "Matematik Macera Evreni")
        }
    }

}

tasks.configureEach {
    if (name in setOf("packageProdRelease", "signProdReleaseBundle", "bundleProdRelease")) {
        doFirst {
            check(hasUploadKey) { "Production signing requires android/key.properties and the Play upload keystore." }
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
