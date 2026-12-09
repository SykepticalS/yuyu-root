package com.sykepticals.injector.root

import java.io.File
import java.nio.file.Files
import java.util.concurrent.TimeUnit
import org.junit.Assert.*
import org.junit.Test

/** Runs the generated POSIX scripts on a disposable host tree; never invokes su. */
class RootScriptsTest {
    private fun execute(work: File, script: String, extraFunctions: String = ""): Pair<Int, String> {
        val file = File(work, "test.sh")
        // Android chown and PATH are environment details. File/transaction logic is unchanged.
        file.writeText(script.replace("PATH=/system/bin:/system/xbin", "PATH=/usr/bin:/bin\nchown() { return 0; }\n$extraFunctions"))
        val process = ProcessBuilder("sh", file.absolutePath).redirectErrorStream(true).start()
        assertTrue("Script did not terminate", process.waitFor(15, TimeUnit.SECONDS))
        return process.exitValue() to process.inputStream.bufferedReader().readText()
    }

    private fun workspace(test: (File, File, File) -> Unit) {
        val work = Files.createTempDirectory("root-script").toFile()
        val external = File(work, "external").apply { mkdir() }
        val transaction = File(work, "transaction").apply { mkdir() }
        listOf("new", "backup", "started").forEach { File(transaction, it).mkdir() }
        File(external, "Android/data/game/files/assets").mkdirs()
        try { test(work, external, transaction) }
        finally { work.deleteRecursively() }
    }

    @Test fun installsQuotedNamesWithoutExecutingThem() = workspace { work, external, transaction ->
        val name = "Art/skin ' \$(touch BAD).unity3d"
        File(transaction, "new/$name").apply { parentFile.mkdirs(); writeText("new skin") }
        val result = execute(work, RootScripts.install(external, "Android/data/game/files/assets", 10001, transaction, listOf(name), "test-nonce"))
        assertEquals(result.second, 0, result.first)
        assertEquals("new skin", File(external, "Android/data/game/files/assets/$name").readText())
        assertTrue(File(transaction, "complete").isFile)
        assertFalse(File(work, "BAD").exists())
        assertFalse(File("BAD").exists())
    }

    @Test fun rollsBackExistingAndNewFilesAfterWriteFailure() = workspace { work, external, transaction ->
        val assets = File(external, "Android/data/game/files/assets")
        File(assets, "one.unity3d").writeText("old one")
        File(assets, "two.unity3d").writeText("old two")
        val names = listOf("one.unity3d", "new.unity3d", "two.unity3d")
        names.forEach { File(transaction, "new/$it").writeText("replacement") }
        val result = execute(work, RootScripts.install(external, "Android/data/game/files/assets", 10001, transaction, names, "rollback-test"),
            "cat() { case \"\$1\" in */new/two.unity3d) return 1 ;; *) command cat \"\$@\" ;; esac; }")
        assertNotEquals(result.second, 0, result.first)
        assertEquals("old one", File(assets, "one.unity3d").readText())
        assertEquals("old two", File(assets, "two.unity3d").readText())
        assertFalse(File(assets, "new.unity3d").exists())
        assertTrue(File(transaction, "rollback-complete").isFile)
        assertFalse(File(transaction, "complete").exists())
        assertFalse(assets.listFiles()!!.any { ".sykepticals-" in it.name })
    }

    @Test fun refusesSymlinkEscapeWithoutChangingOtherFiles() = workspace { work, external, transaction ->
        val assets = File(external, "Android/data/game/files/assets")
        val outside = File(work, "outside").apply { mkdir() }
        val victim = File(outside, "victim").apply { writeText("preserved") }
        Files.createSymbolicLink(File(assets, "link").toPath(), outside.toPath())
        File(transaction, "new/link/victim").apply { parentFile.mkdirs(); writeText("bad") }
        val result = execute(work, RootScripts.install(external, "Android/data/game/files/assets", 10001, transaction, listOf("link/victim"), "symlink-test"))
        assertNotEquals(result.second, 0, result.first)
        assertEquals("preserved", victim.readText())
        assertTrue(File(transaction, "started").listFiles()!!.isEmpty())
    }

    @Test fun cleanupRejectsDirectoryBeforeDeletingAnyFile() = workspace { work, external, _ ->
        val assets = File(external, "Android/data/game/files/assets")
        val kept = File(assets, "kept").apply { writeText("preserved") }
        File(assets, "directory").mkdir()
        val result = execute(work, RootScripts.deleteFiles(external, listOf("Android/data/game/files/assets/kept", "Android/data/game/files/assets/directory")))
        assertNotEquals(result.second, 0, result.first)
        assertEquals("preserved", kept.readText())
    }

    @Test fun cleanupNeverFollowsSymlinks() = workspace { work, external, _ ->
        val outside = File(work, "outside").apply { mkdir() }
        val victim = File(outside, "victim").apply { writeText("preserved") }
        Files.createSymbolicLink(File(external, "link").toPath(), outside.toPath())
        val result = execute(work, RootScripts.deleteFiles(external, listOf("link/victim")))
        assertNotEquals(result.second, 0, result.first)
        assertEquals("preserved", victim.readText())
    }
}
