package com.sykepticals.injector.shizuku

import com.sykepticals.injector.engine.GamePackages
import org.junit.Assert.*
import org.junit.Test

class ShizukuTargetPolicyTest {
    @Test fun callerMustMatchTheExactApplicationUidIncludingAndroidUser() {
        ShizukuTargetPolicy.requireCaller(10_042, 10_042)
        ShizukuTargetPolicy.requireCaller(1_010_042, 1_010_042)
        listOf(0, 2000, 10_043, 1_010_042).forEach { caller ->
            assertThrows(SecurityException::class.java) { ShizukuTargetPolicy.requireCaller(10_042, caller) }
        }
        assertThrows(IllegalArgumentException::class.java) { ShizukuTargetPolicy.requireCaller(2000, 2000) }
    }

    @Test fun gameMustBeAllowlistedAndInstalledForTheSameAndroidUser() {
        GamePackages.supported.forEach { game ->
            ShizukuTargetPolicy.requireGame(10_042, game, 10_123)
            ShizukuTargetPolicy.requireGame(1_010_042, game, 1_010_123)
        }
        listOf("com.example.other", "com.mobile.legends.evil", "../com.mobile.legends").forEach { game ->
            assertThrows(IllegalArgumentException::class.java) { ShizukuTargetPolicy.requireGame(10_042, game, 10_123) }
        }
        assertThrows(IllegalArgumentException::class.java) {
            ShizukuTargetPolicy.requireGame(10_042, "com.mobile.legends", 1_010_123)
        }
        assertThrows(IllegalArgumentException::class.java) {
            ShizukuTargetPolicy.requireGame(1_010_042, "com.mobile.legends", 10_123)
        }
        assertThrows(IllegalArgumentException::class.java) {
            ShizukuTargetPolicy.requireGame(10_042, "com.mobile.legends", 2000)
        }
    }

    @Test fun storageAndMarkerTargetsAreDerivedFromVerifiedIdentity() {
        assertEquals("/storage/emulated/0", ShizukuTargetPolicy.externalRoot(10_042).path)
        assertEquals("/storage/emulated/10", ShizukuTargetPolicy.externalRoot(1_010_042).path)
        assertEquals("Android/data/com.mobile.legends/files/dragon2017/assets", ShizukuTargetPolicy.assetsRelative("com.mobile.legends"))
        assertEquals("Android/data/com.mobile.legends/files/dragon2017/config.ini", ShizukuTargetPolicy.markerRelative("com.mobile.legends"))
        assertThrows(IllegalArgumentException::class.java) { ShizukuTargetPolicy.externalRoot(0) }
        assertThrows(IllegalArgumentException::class.java) { ShizukuTargetPolicy.assetsRelative("../outside") }
        assertThrows(IllegalArgumentException::class.java) { ShizukuTargetPolicy.markerRelative("com.example.other") }
    }

}
