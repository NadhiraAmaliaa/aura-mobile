import java.util.Properties

plugins {
    id("com.android.application")
    // The Google Services plugin must be applied after the Android plugin.
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Google Maps API key is kept out of source control: it lives in the
// git-ignored local.properties and is injected as a manifest placeholder.
val mapsApiKey: String =
    run {
        val properties = Properties()
        val localFile = rootProject.file("local.properties")
        if (localFile.exists()) {
            localFile.inputStream().use { properties.load(it) }
        }
        properties.getProperty("MAPS_API_KEY") ?: ""
    }

// Release signing comes from the git-ignored android/key.properties (storeFile,
// storePassword, keyAlias, keyPassword); the keystore itself lives outside the
// repository. Debug and profile builds keep the standard debug key and need
// none of this. Release builds never fall back to the debug key: if the file
// is missing or incomplete, any release build fails (see the guard below).
// Messages name the missing setting only, never a value.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties =
    Properties().apply {
        if (keystorePropertiesFile.exists()) {
            keystorePropertiesFile.inputStream().use { load(it) }
        }
    }
val releaseSigningProblem: String? =
    run {
        if (!keystorePropertiesFile.exists()) {
            return@run "android/key.properties was not found"
        }
        val missing =
            listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
                .firstOrNull { keystoreProperties.getProperty(it).isNullOrBlank() }
        if (missing != null) {
            return@run "android/key.properties has no value for '$missing'"
        }
        if (!file(keystoreProperties.getProperty("storeFile")).isFile) {
            return@run "the keystore named by storeFile in android/key.properties does not exist"
        }
        null
    }

android {
    namespace = "id.aura.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "id.aura.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Consumed by AndroidManifest.xml -> com.google.android.geo.API_KEY.
        manifestPlaceholders["MAPS_API_KEY"] = mapsApiKey
    }

    signingConfigs {
        if (releaseSigningProblem == null) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Only the dedicated release key; there is deliberately no else
            // branch, and the guard below stops any release build without it.
            if (releaseSigningProblem == null) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

// Fail before any work when a release build or packaging task is requested
// without release signing, so no unsigned or debug-signed release is produced.
// Covers assemble/bundle/package/sign/install tasks of every release variant
// (`flutter build apk|appbundle --release`, `flutter run --release`, Gradle).
val appProject = project
val releasePackagingTask =
    Regex("^(assemble|bundle|package|sign|install|validateSigning).*Release.*")
gradle.taskGraph.whenReady {
    val problem = releaseSigningProblem ?: return@whenReady
    val requested =
        allTasks.firstOrNull { it.project == appProject && releasePackagingTask.matches(it.name) }
            ?: return@whenReady
    throw GradleException(
        "Release signing is not configured: $problem (task ${requested.path}). " +
            "Create android/key.properties pointing at the AURA release keystore. " +
            "Release builds never fall back to the debug key.",
    )
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
