import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 카카오 네이티브 앱 키는 git에 올라가지 않는 android/local.properties에서 읽어요.
// (예시: android/local.properties.example)
val localProperties = Properties().apply {
    val file = rootProject.file("local.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val kakaoNativeAppKey: String = localProperties.getProperty("kakao.nativeAppKey") ?: ""

val uploadKeyPropertiesFile = rootProject.file("key.properties")
val uploadKeyProperties = Properties().apply {
    if (uploadKeyPropertiesFile.isFile) {
        uploadKeyPropertiesFile.inputStream().use { load(it) }
    }
}

val signingFields = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val missingSigningFields = signingFields.filter { uploadKeyProperties.getProperty(it).isNullOrBlank() }
val uploadKeystore = uploadKeyProperties.getProperty("storeFile")
    ?.takeIf { it.isNotBlank() }
    ?.let { rootProject.file(it) }

val verifyUploadSigning = tasks.register("verifyUploadSigning") {
    val hasProperties = uploadKeyPropertiesFile.isFile
    val hasKeystore = uploadKeystore?.isFile == true
    doLast {
        if (!hasProperties) {
            throw GradleException("Android release signing requires android/key.properties.")
        }
        if (missingSigningFields.isNotEmpty()) {
            throw GradleException("Missing release signing fields: " + missingSigningFields.joinToString())
        }
        if (!hasKeystore) {
            throw GradleException("Release keystore not found. Check storeFile in android/key.properties.")
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(verifyUploadSigning)
}

android {
    namespace = "site.toggleme.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "site.toggleme.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // AndroidManifest.xml의 ${kakaoNativeAppKey} 자리에 키를 넣어줘요.
        manifestPlaceholders["kakaoNativeAppKey"] = kakaoNativeAppKey
    }

    val uploadSigning = if (missingSigningFields.isEmpty() && uploadKeystore?.isFile == true) {
        signingConfigs.create("release") {
            storeFile = uploadKeystore
            storePassword = uploadKeyProperties.getProperty("storePassword")
            keyAlias = uploadKeyProperties.getProperty("keyAlias")
            keyPassword = uploadKeyProperties.getProperty("keyPassword")
        }
    } else {
        null
    }

    buildTypes {
        release {
            signingConfig = uploadSigning
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
