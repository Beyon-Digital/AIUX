plugins {
    id("com.android.application")
    kotlin("android")
    id("org.jetbrains.kotlin.plugin.compose")
}

// Gallery for the Compose elements only: no Rust core, no NDK.
android {
    namespace = "aiux.gallery"
    compileSdk = 36

    defaultConfig {
        applicationId = "aiux.gallery"
        minSdk = 24
        targetSdk = 36
        versionCode = 1
        versionName = "0.1"
    }

    buildFeatures { compose = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }

    // The element fixtures ship as assets/elements/<id>.json.
    val copyElementFixtures = tasks.register<Copy>("copyElementFixtures") {
        from("${rootDir}/design/fixtures/elements") { include("*.json") }
        into(layout.buildDirectory.dir("generated/assets/elements"))
    }
    sourceSets["main"].assets.srcDir(layout.buildDirectory.dir("generated/assets"))
    tasks.named("preBuild") { dependsOn(copyElementFixtures) }
}

dependencies {
    implementation(project(":renderers:compose-elements"))
    implementation(platform("androidx.compose:compose-bom:2024.12.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.9.3")
}
