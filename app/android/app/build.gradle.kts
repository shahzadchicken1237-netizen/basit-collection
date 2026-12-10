import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Har app ki apni upload key (Play Store). Ye files git mein nahi jatin.
//   key.properties           -> Basit Collections  (basit-upload.jks)
//   key-basitmart.properties -> Basit Mart          (basitmart-upload.jks)
fun loadKeys(name: String) = Properties().apply {
    val f = rootProject.file(name)
    if (f.exists()) load(FileInputStream(f))
}
val basitKeys = loadKeys("key.properties")
val basitMartKeys = loadKeys("key-basitmart.properties")

android {
    // namespace = Kotlin/Java code ka package (MainActivity). Ye dono apps mein same rehta hai;
    // Play Store par app ki pehchan "applicationId" se hoti hai (neeche flavors mein).
    namespace = "pk.basitcollection.basit_collection"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (basitKeys["storeFile"] != null) {
            create("basit") {
                keyAlias = basitKeys["keyAlias"] as String
                keyPassword = basitKeys["keyPassword"] as String
                storeFile = file(basitKeys["storeFile"] as String)
                storePassword = basitKeys["storePassword"] as String
            }
        }
        if (basitMartKeys["storeFile"] != null) {
            create("basitmart") {
                keyAlias = basitMartKeys["keyAlias"] as String
                keyPassword = basitMartKeys["keyPassword"] as String
                storeFile = file(basitMartKeys["storeFile"] as String)
                storePassword = basitMartKeys["storePassword"] as String
            }
        }
    }

    // Ek code, do apps. Build: --flavor basit  /  --flavor basitmart
    // (sath mein --dart-define=BRAND=... ; tool/build_*.ps1 dono khud lagate hain)
    flavorDimensions += "brand"
    productFlavors {
        create("basit") {
            dimension = "brand"
            // Play Store par LIVE app — ye ID kabhi na badlein
            applicationId = "pk.basitcollection.basit_collection"
            manifestPlaceholders["appLabel"] = "Basit Collections"
            signingConfig = signingConfigs.findByName("basit") ?: signingConfigs.getByName("debug")
        }
        create("basitmart") {
            dimension = "brand"
            applicationId = "pk.basitmart.app"
            manifestPlaceholders["appLabel"] = "Basit Mart"
            signingConfig = signingConfigs.findByName("basitmart") ?: signingConfigs.getByName("debug")
        }
    }

    buildTypes {
        release {
            // Signing upar har flavor ki apni key se hoti hai.
            // Key ki file na mile to debug key (sirf local testing; Play Store isay qubool nahi karta).
        }
    }
}

flutter {
    source = "../.."
}
