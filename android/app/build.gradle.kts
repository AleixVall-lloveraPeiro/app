plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.app"
    compileSdk = 35
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.example.app"
        minSdk = 22
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Usa el debug SigningConfig para pruebas rápidas
        getByName("debug")
        // Si quieres release, agrega aquí tu keystore y contraseña
    }

    buildTypes {
        getByName("debug") {
            // debug usa signingConfig por defecto
        }
        getByName("release") {
            isMinifyEnabled = false // evita errores de shrinkResources
            isShrinkResources = false // desactiva eliminar recursos para release
            signingConfig = signingConfigs.getByName("debug") // solo para pruebas
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}