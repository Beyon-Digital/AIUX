plugins {
    id("com.android.application")
    kotlin("android")
    kotlin("plugin.serialization")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "aiux.example"
    compileSdk = 36

    defaultConfig {
        applicationId = "aiux.example"
        minSdk = 24
        targetSdk = 36
        versionCode = 1
        versionName = "0.2"
    }

    buildFeatures { compose = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }

    // Assets are copied from their single source of truth at build time, so nothing is duplicated in git.
    val copyConformanceFixtures = tasks.register<Copy>("copyConformanceFixtures") {
        from("${rootDir}/conformance/fixtures") { include("*.json") }
        into(layout.buildDirectory.dir("generated/assets/fixtures"))
    }
    val copyElementFixtures = tasks.register<Copy>("copyElementFixtures") {
        from("${rootDir}/design/fixtures/elements") { include("*.json") }
        into(layout.buildDirectory.dir("generated/assets/elements"))
    }
    val copyDemoScenario = tasks.register<Copy>("copyDemoScenario") {
        val scenario = file("${rootDir}/design/fixtures/demo/scenario.json")
        from(scenario)
        into(layout.buildDirectory.dir("generated/assets/demo"))
        doFirst {
            check(scenario.isFile) { "missing live demo script: $scenario (see design/fixtures/demo/README.md)" }
        }
    }
    sourceSets["main"].assets.srcDir(layout.buildDirectory.dir("generated/assets"))
    tasks.named("preBuild") { dependsOn(copyConformanceFixtures, copyElementFixtures, copyDemoScenario) }

    // The element gallery's registry (galleryElements and its fixture loader) is reused as source.
    // Its Activity is excluded: the demo has its own Elements tab, and the gallery manifest is not merged.
    sourceSets["main"].kotlin.srcDir("${rootDir}/examples/android-gallery/src/main/kotlin")
}

kotlin.sourceSets.getByName("main").kotlin.exclude("**/GalleryActivity.kt")

dependencies {
    implementation(project(":renderers:compose"))
    implementation(project(":bindings:kotlin"))
    implementation(platform("androidx.compose:compose-bom:2024.12.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    testImplementation(kotlin("test"))
    testImplementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.9.0")
}
