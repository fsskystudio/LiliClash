import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val localProperties = Properties().apply {
    val localPropertiesFile = rootProject.file("local.properties")
    if (localPropertiesFile.exists()) {
        localPropertiesFile.inputStream().use { load(it) }
    }
}

val releaseStoreFile = file("keystore.jks")
val releaseStorePassword = localProperties.getProperty("storePassword")
val releaseKeyAlias = localProperties.getProperty("keyAlias")
val releaseKeyPassword = localProperties.getProperty("keyPassword")
val hasReleaseSigning = releaseStoreFile.exists() &&
    releaseStorePassword != null &&
    releaseKeyAlias != null &&
    releaseKeyPassword != null

// -PliliBeta=true（或环境变量 ORG_GRADLE_PROJECT_liliBeta=true）时构建可
// 与正式版并存安装的测试版：包名追加 .beta，桌面名改为「狸哩Clash Beta」。
// 默认构建不受影响，正式版仍是 com.fsskystudio.liliclash。
val liliBeta = (findProperty("liliBeta") as String?)
    ?.let { it.equals("true", ignoreCase = true) || it == "1" } == true

android {
    namespace = "com.follow.clash"
    compileSdk = libs.versions.compileSdk.get().toInt()
    ndkVersion = libs.versions.ndkVersion.get()

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.fsskystudio.liliclash"
        minSdk = flutter.minSdkVersion
        targetSdk = libs.versions.targetSdk.get().toInt()
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["liliWidgetLabel"] = "@string/lili_widget_label"
        manifestPlaceholders["liliDebugLabel"] = "狸哩clash Debug"
        if (liliBeta) {
            // app_name 定义在 common 模块里，app 层 resValue 覆盖它（同模块
            // 重名才会冲突）；Beta 的 launcher / 磁贴 / 通知渠道都跟着变。
            resValue("string", "app_name", "狸哩Clash Beta")
            manifestPlaceholders["liliWidgetLabel"] = "狸哩Clash Beta 开关"
            manifestPlaceholders["liliDebugLabel"] = "狸哩Clash Beta Debug"
        }
    }

    signingConfigs {
        // Pinned debug keystore: the default one lives under the build
        // machine's home, which drifted once and changed the signature.
        getByName("debug") {
            // Pin the keystore when it is present (the public repo does not ship
            // it); otherwise fall back to Gradle's default debug keystore.
            val pinnedDebug = file("../../../lili-debug.keystore")
            if (pinnedDebug.exists()) {
                storeFile = pinnedDebug
                storePassword = "android"
                keyAlias = "androiddebugkey"
                keyPassword = "android"
            }
        }
        if (hasReleaseSigning) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    buildTypes {
        debug {
            isMinifyEnabled = false
            applicationIdSuffix = if (liliBeta) ".beta.dev" else ".dev"
        }

        release {
            isMinifyEnabled = true
            isShrinkResources = true
            if (liliBeta) {
                applicationIdSuffix = ".beta"
            }
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                // 狸哩clash ships debug-signed; keep the real applicationId
                // so it installs beside upstream FlClash, not as a .dev build.
                signingConfig = signingConfigs.getByName("debug")
            }

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    sourceSets {
        // Unit tests live under android/tests/ instead of each module's src/test.
        getByName("test").java.setSrcDirs(listOf("../tests/app"))
        getByName("test").kotlin.setSrcDirs(listOf("../tests/app"))
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation(project(":service"))
    implementation(project(":common"))
    implementation(project(":core"))
    implementation(libs.core.splashscreen)
    implementation(libs.gson)
    implementation(libs.smali.dexlib2) {
        exclude(group = "com.google.guava", module = "guava")
    }
    testImplementation(libs.junit)
    testImplementation(libs.kotlinx.coroutines.test)
}
