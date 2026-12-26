plugins {
    id("com.android.application")
}

android {
    namespace = "com.virensdd.rocinante.voiceprobe"
    compileSdk = 37

    defaultConfig {
        applicationId = "com.virensdd.rocinante.voiceprobe"
        // The model download callbacks need Android 14, which the test phone has.
        minSdk = 34
        targetSdk = 37
        versionCode = 1
        versionName = "0.1"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    implementation(project(":core"))
}
