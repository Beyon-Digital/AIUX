rootProject.name = "aiux"

pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
    }
}

include("renderers:compose", "renderers:compose-elements", "examples:android-native", "examples:android-gallery", "bindings:kotlin")
