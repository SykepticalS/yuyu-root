package com.sykepticals.injector.engine

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class AccessMethodTest {
    @Test fun explicitSelectionIsPreservedAndOnlyMissingLegacySelectionDefaultsToRoot() {
        assertEquals(AccessMethod.ROOT, AccessMethod.fromChannel(null))
        assertEquals(AccessMethod.ROOT, AccessMethod.fromChannel("root"))
        assertEquals(AccessMethod.SHIZUKU, AccessMethod.fromChannel("shizuku"))
    }

    @Test fun unknownOrAmbiguousNamesCannotFallBackToRoot() {
        listOf("auto", "SHIZUKU", " root ", "").forEach { value ->
            assertThrows(
                "An invalid backend must fail instead of acquiring root: '$value'",
                IllegalArgumentException::class.java
            ) { AccessMethod.fromChannel(value) }
        }
    }

    @Test fun nonStringChannelValuesCannotBeTreatedAsMissingOrCoercedToABackend() {
        listOf<Any>(0, true, listOf("shizuku"), mapOf("accessMethod" to "root"))
            .forEach { value ->
                assertThrows(IllegalArgumentException::class.java) {
                    AccessMethod.fromChannel(value)
                }
            }
    }
}
