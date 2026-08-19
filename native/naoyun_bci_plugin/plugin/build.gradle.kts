plugins {
    id("com.android.library")
}

android {
    namespace = "org.godotengine.plugin.naoyunbci"
    compileSdk {
        version = release(36) {
            minorApiLevel = 1
        }
    }

    defaultConfig {
        minSdk = 24
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
}

dependencies {
    // Godot is supplied by the final game APK. Keep it out of this plugin AAR.
    compileOnly("org.godotengine:godot:4.7.1.stable")
}
