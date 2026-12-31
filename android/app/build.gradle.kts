plugins {
    id("com.android.application")
    kotlin("android")
    kotlin("plugin.compose")
}

android {
    namespace = "deck.app"
    compileSdk = 36
    defaultConfig {
        applicationId = "io.github.hery21.deck"
        minSdk = 31
        targetSdk = 36
        versionCode = 4
        versionName = "0.4.0"
        // The address of a server that stands for YouTube, for the test in the emulator. Never set for an app that is given to people.
        val standIn = providers.gradleProperty("deckStandIn").getOrElse("")
        buildConfigField("String", "STAND_IN", "\"$standIn\"")
        manifestPlaceholders["cleartext"] = standIn.isNotEmpty()
    }
    testOptions.unitTests.isReturnDefaultValues = true
    buildFeatures.compose = true
    buildFeatures.buildConfig = true
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            // Only for trying it out. What is given to people is signed anew: see tools/sign.sh.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        allWarningsAsErrors.set(true)
    }
}

dependencies {
    implementation(project(":core"))
    implementation(platform("androidx.compose:compose-bom:2025.10.00"))
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.activity:activity-compose:1.11.0")
    implementation("androidx.media3:media3-exoplayer:1.8.0")
    implementation("androidx.media3:media3-exoplayer-hls:1.8.0")
    implementation("androidx.media3:media3-session:1.8.0")
    implementation("io.coil-kt.coil3:coil-compose:3.3.0")
    implementation("io.coil-kt.coil3:coil-network-okhttp:3.3.0")
    testImplementation(kotlin("test"))
}
