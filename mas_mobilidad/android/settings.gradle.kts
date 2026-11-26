pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        // Fallback mirror first when dl.google.com times out on local networks.
        maven { url = uri("https://maven.aliyun.com/repository/google") }
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.0" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
}

// Ensure all Flutter plugin subprojects can also resolve Google Android artifacts
// via the reachable mirror when dl.google.com times out.
gradle.beforeProject {
    buildscript.repositories.maven {
        url = uri("https://maven.aliyun.com/repository/google")
    }
    repositories.maven {
        url = uri("https://maven.aliyun.com/repository/google")
    }
}

include(":app")
