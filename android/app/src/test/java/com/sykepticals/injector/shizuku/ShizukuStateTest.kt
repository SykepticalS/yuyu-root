package com.sykepticals.injector.shizuku

import org.junit.Assert.assertEquals
import org.junit.Test

class ShizukuStateTest {
    @Test fun binderDeathInvalidatesAnOtherwiseCachedGrant() {
        assertEquals(
            "not_running",
            ShizukuState.resolve(
                managerInstalled = true,
                binderAlive = false,
                supported = true,
                permissionGranted = true
            )
        )
    }

    @Test fun managerRemovalInvalidatesAGrantEvenIfTheBinderStillLooksAlive() {
        assertEquals(
            "unavailable",
            ShizukuState.resolve(
                managerInstalled = false,
                binderAlive = true,
                supported = true,
                permissionGranted = true
            )
        )
    }

    @Test fun anUnsupportedLiveServerCannotAuthorizeFromACachedGrant() {
        assertEquals(
            "unsupported",
            ShizukuState.resolve(
                managerInstalled = true,
                binderAlive = true,
                supported = false,
                permissionGranted = true
            )
        )
    }

    @Test fun anExplicitPermissionDecisionDistinguishesUnrequestedDeniedAndGrantedAccess() {
        fun withPermission(granted: Boolean, denied: Boolean) = ShizukuState.resolve(
            managerInstalled = true,
            binderAlive = true,
            supported = true,
            permissionGranted = granted,
            explicitlyDenied = denied
        )

        assertEquals("permission_required", withPermission(granted = false, denied = false))
        assertEquals("denied", withPermission(granted = false, denied = true))
        assertEquals("granted", withPermission(granted = true, denied = false))
    }
}
