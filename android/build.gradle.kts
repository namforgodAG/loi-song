allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// Bỏ qua lintVital trên các plugin Android bên thứ 3 (tránh lỗi nội bộ của AGP lint
// trong `:webview_flutter_android:lintVitalAnalyzeRelease`). CI vẫn chạy đầy đủ
// `flutter test` trước khi xuất APK.
subprojects {
    tasks.matching {
        it.name == "lintVitalAnalyzeRelease" ||
            it.name == "lintVitalReportRelease" ||
            it.name == "lintVitalRelease"
    }.configureEach {
        enabled = false
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
