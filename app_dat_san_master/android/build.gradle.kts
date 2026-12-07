//buildscript {
//    dependencies {
//        classpath("com.google.gms:google-services:4.4.2")
//    }
//}
//
//allprojects {
//    repositories {
//        google()
//        mavenCentral()
//    }
//}
//
//val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
//rootProject.layout.buildDirectory.value(newBuildDir)
//
//subprojects {
//    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
//    project.layout.buildDirectory.value(newSubprojectBuildDir)
//    project.evaluationDependsOn(":app")
//}
////subprojects {
////    project.evaluationDependsOn(":app")
////}
//
//tasks.register<Delete>("clean") {
//    delete(rootProject.layout.buildDirectory)
//}
//



//buildscript {
//    repositories {
//        google()
//        mavenCentral()
//    }
//
//    dependencies {
//        classpath("com.google.gms:google-services:4.4.2")
//    }
//}
//
//allprojects {
//    repositories {
//        google()
//        mavenCentral()
//    }
//}
//
//val newBuildDir: Directory =
//    rootProject.layout.buildDirectory.dir("../../build").get()
//rootProject.layout.buildDirectory.value(newBuildDir)
//
//subprojects {
//    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
//    project.layout.buildDirectory.value(newSubprojectBuildDir)
//
//    project.evaluationDependsOn(":app")
//}
//
//
//// 🔥 FIX Firebase buildConfig error
//subprojects {
//    afterEvaluate { project ->
//        if (project.hasProperty("android")) {
//            project.android.buildFeatures.buildConfig = true
//        }
//    }
//}
//
//
//tasks.register<Delete>("clean") {
//    delete(rootProject.layout.buildDirectory)
//}

// File: `android/build.gradle.kts`

// ✨ Không cần buildscript nữa — plugins đã được khai báo trong settings.gradle.kts


// android/build.gradle.kts

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir = rootProject.layout.projectDirectory.dir("../build")
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    // 1. Cấu hình thư mục build
    val newSubprojectBuildDir = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // 2. Đăng ký xử lý fix lỗi Firebase (Phải đặt TRƯỚC evaluationDependsOn)
    afterEvaluate {
        // Nếu không phải Android module → bỏ qua
        val androidExt = project.extensions.findByName("android") ?: return@afterEvaluate

        try {
            // Logic cũ của bạn: bật buildConfig qua reflection để tránh lỗi
            val buildFeaturesMethod = androidExt::class.java.methods
                .firstOrNull { it.name == "getBuildFeatures" }
                ?: return@afterEvaluate

            val buildFeatures = buildFeaturesMethod.invoke(androidExt)

            val setBuildConfigMethod = buildFeatures::class.java.methods
                .firstOrNull { it.name == "setBuildConfig" }
                ?: return@afterEvaluate

            setBuildConfigMethod.invoke(buildFeatures, true)

        } catch (e: Exception) {
            println("Warning: Could not enable buildConfig for ${project.name}: $e")
        }
    }

    // 3. Khai báo phụ thuộc vào :app (Đặt ở CUỐI CÙNG)
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}










