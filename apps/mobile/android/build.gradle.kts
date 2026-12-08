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

val workspaceLocalProperties = java.util.Properties().apply {
    val file = rootProject.file("local.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val workspaceBuildTools = "36.1.0"
val workspaceNdk = workspaceLocalProperties.getProperty("workspace.ndk.dir")

// Flutter plugin modules pin their own build-tools revision, and the workspace
// NDK is not installed into the machine-wide SDK. Apply both to every Android
// module before any project is evaluated.
subprojects {
    if (name == "workmanager_android") {
        // workmanager_android skips the Kotlin plugin on AGP 9, assuming built-in
        // Kotlin; the Flutter template disables built-in Kotlin, so apply it here.
        pluginManager.apply("org.jetbrains.kotlin.android")
    }
    listOf("com.android.application", "com.android.library").forEach { pluginId ->
        plugins.withId(pluginId) {
            extensions.findByName("android")?.let { ext ->
                runCatching {
                    ext.javaClass.getMethod("setBuildToolsVersion", String::class.java)
                        .invoke(ext, workspaceBuildTools)
                }
                if (workspaceNdk != null) {
                    runCatching {
                        ext.javaClass.getMethod("setNdkPath", String::class.java)
                            .invoke(ext, workspaceNdk)
                    }
                }
            }
        }
    }
}

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// workmanager_android compiles Java at 1.8 but Kotlin defaults to the Gradle
// JVM target; align the Java side with Kotlin instead of downgrading Kotlin.
gradle.projectsEvaluated {
    val jvmTarget = JavaVersion.current().toString()
    findProject(":workmanager_android")?.tasks?.withType(JavaCompile::class.java)?.configureEach {
        sourceCompatibility = jvmTarget
        targetCompatibility = jvmTarget
    }
}
