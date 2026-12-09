package com.sykepticals.injector.root

import java.io.File
import java.nio.file.Files
import org.junit.Assert.*
import org.junit.Test

class PathPolicyTest {
    @Test fun rejectsTraversalAndAmbiguousPaths() {
        listOf("../outside", "Art/../outside", "/data/file", "Art//file", "./file", "Art\\file", "C:/file", "Art/\nfile", "Art/", "").forEach { path ->
            assertThrows("$path should be rejected", IllegalArgumentException::class.java) { PathPolicy.relative(path) }
        }
        assertEquals("Art/android/a.unity3d", PathPolicy.relative("Art/android/a.unity3d"))
        assertEquals("Art/android", PathPolicy.relative("Art/android/", directory = true))
    }

    @Test fun rejectsSiblingPrefixAndSymbolicLinkEscape() {
        val root = Files.createTempDirectory("path-policy").toFile()
        try {
            val allowed = File(root, "cache").apply { mkdir() }
            val outside = File(root, "cache-evil").apply { mkdir() }
            assertThrows(IllegalArgumentException::class.java) { PathPolicy.relativeTo(allowed, File(outside, "x")) }
            Files.createSymbolicLink(File(allowed, "link").toPath(), outside.toPath())
            assertThrows(IllegalArgumentException::class.java) { PathPolicy.localFile(allowed, File(allowed, "link/x")) }
            assertThrows(IllegalArgumentException::class.java) { PathPolicy.localFile(allowed, File(allowed, "../cache-evil/x")) }
        } finally { root.deleteRecursively() }
    }

    @Test fun shellArgumentsRemainLiteral() {
        val input = "skin ' quoted \$(touch do-not-create); `id`"
        val process = ProcessBuilder("sh", "-c", "printf '%s' ${PathPolicy.quote(input)}").start()
        assertEquals(input, process.inputStream.bufferedReader().readText())
        assertEquals(0, process.waitFor())
    }
}
