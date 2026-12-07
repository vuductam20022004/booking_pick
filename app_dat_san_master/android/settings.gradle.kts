//pluginManagement {
//    val flutterSdkPath = run {
//        val properties = java.util.Properties()
//        file("local.properties").inputStream().use { properties.load(it) }
//        val flutterSdkPath = properties.getProperty("flutter.sdk")
//        require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
//        flutterSdkPath
//    }
//
//    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")
//
//    repositories {
//        google()
//        mavenCentral()
//        gradlePluginPortal()
//    }
//}
//
//plugins {
//    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
//    id("com.android.application") version "8.7.0" apply false
//    id("org.jetbrains.kotlin.android") version "1.8.22" apply false
//    id("com.google.gms.google-services") version "4.4.0" apply false
//}
//
//include(":app")


pluginManagement {
    val flutterSdkPath = run {
        val properties = java.util.Properties()
        file("local.properties").inputStream().use { properties.load(it) }
        val sdk = properties.getProperty("flutter.sdk")
        require(sdk != null) { "flutter.sdk not set in local.properties" }
        sdk
    }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
        maven { url = uri("https://storage.googleapis.com/download.flutter.io") }
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.PREFER_SETTINGS)
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
        maven { url = uri("https://storage.googleapis.com/download.flutter.io")}
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.7.0" apply false
    // Kotlin 2.x la BAT BUOC ke tu khi them geolocator: geolocator_linux keo
    // theo package_info_plus 9.x, ma code Kotlin cua package nay khong bien
    // dich duoc bang Kotlin 1.9.24 (loi "Too many arguments for public
    // constructor String()"). Android build se do ca module Android cua moi
    // plugin, ke ca plugin chi dung cho Linux, nen khong tranh duoc bang cach
    // bo qua nen tang.
    // AGP 8.7.0 + Gradle 8.10.2 o duoi da du moi cho Kotlin 2.x.
    id("org.jetbrains.kotlin.android") version "2.1.0" apply false
    id("com.google.gms.google-services") version "4.4.2" apply false
}

include(":app")



