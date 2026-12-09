package com.sykepticals.injector.shizuku

import com.sykepticals.injector.engine.GamePackages
import java.io.File

/** Values are derived from Binder identity and PackageManager, never from an absolute channel path. */
object ShizukuTargetPolicy {
    private const val PER_USER_RANGE = 100_000

    fun requireCaller(ownerUid: Int, callerUid: Int) {
        require(ownerUid >= 10_000) { "Invalid application identity" }
        if (callerUid != ownerUid) throw SecurityException("This service belongs to a different application user")
    }

    fun requireGame(ownerUid: Int, packageName: String, gameUid: Int) {
        require(packageName in GamePackages.supported) { "Unsupported game package" }
        require(ownerUid >= 10_000 && gameUid >= 10_000 &&
            ownerUid / PER_USER_RANGE == gameUid / PER_USER_RANGE) { "Game belongs to a different Android user" }
    }

    fun externalRoot(ownerUid: Int): File {
        require(ownerUid >= 10_000) { "Invalid application identity" }
        return File("/storage/emulated/${ownerUid / PER_USER_RANGE}")
    }

    fun assetsRelative(packageName: String): String {
        require(packageName in GamePackages.supported) { "Unsupported game package" }
        return "Android/data/$packageName/files/dragon2017/assets"
    }

    fun markerRelative(packageName: String): String {
        require(packageName in GamePackages.supported) { "Unsupported game package" }
        return "Android/data/$packageName/files/dragon2017/config.ini"
    }
}
