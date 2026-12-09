package com.sykepticals.injector.shizuku

import com.sykepticals.injector.root.SafeArchive
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.attribute.FileTime
import java.nio.file.attribute.PosixFilePermissions
import java.util.zip.CRC32
import org.junit.Assert.*
import org.junit.Test

class ExternalFileTransactionTest {
    private class Workspace {
        val root = Files.createTempDirectory("external-transaction").toFile()
        val external = File(root, "external").apply { mkdir() }
        val relative = "Android/data/com.mobile.legends/files/dragon2017/assets"
        val assets = File(external, relative).apply { mkdirs() }
        val staging = File(root, "staging").apply { mkdir() }
        val transaction = File(root, "transaction").apply { mkdir() }
        val engine = ExternalFileTransaction(external, relative)

        fun stage(name: String, text: String): ValidatedPayload.Entry {
            val bytes = text.toByteArray()
            File(staging, name).apply { parentFile!!.mkdirs(); writeBytes(bytes) }
            return ValidatedPayload.Entry(name, bytes.size.toLong(), CRC32().apply { update(bytes) }.value)
        }

        fun existing(name: String, text: String): File =
            File(assets, name).apply { parentFile!!.mkdirs(); writeText(text) }

        fun install(entries: List<ValidatedPayload.Entry>, afterInstall: (Int) -> Unit = {}) =
            engine.install(staging, entries, transaction, afterInstall)
    }

    private fun withWorkspace(test: Workspace.() -> Unit) {
        val workspace = Workspace()
        try { workspace.test() }
        finally {
            // Test fixtures include symbolic links; cleanup must not follow their targets.
            Files.walk(workspace.root.toPath()).use { paths ->
                paths.sorted(Comparator.reverseOrder()).forEach { Files.deleteIfExists(it) }
            }
        }
    }

    @Test fun installationPreservesExistingMetadataAndMakesNewAssetsReadable() = withWorkspace {
        val old = existing("Art/existing", "old bytes")
        val permissions = PosixFilePermissions.fromString("rw-r-----")
        val modified = FileTime.fromMillis(1_700_000_000_000)
        Files.setPosixFilePermissions(old.toPath(), permissions)
        Files.setLastModifiedTime(old.toPath(), modified)
        install(listOf(stage("Art/existing", "replacement"), stage("new/deep/asset", "new bytes")))
        assertEquals("replacement", old.readText())
        assertEquals(permissions, Files.getPosixFilePermissions(old.toPath()))
        assertEquals(modified, Files.getLastModifiedTime(old.toPath()))
        val created = File(assets, "new/deep/asset")
        assertEquals("new bytes", created.readText())
        assertEquals(PosixFilePermissions.fromString("rw-r--r--"), Files.getPosixFilePermissions(created.toPath()))
        assertTrue(File(transaction, "complete").isFile)
        assertTrue(ExternalFileTransaction.safeToClean(transaction))
        assertFalse(assets.walkTopDown().any { it.name.startsWith(".sykepticals-") })
    }

    @Test fun failureRollsBackBothOverwrittenAndNewFiles() = withWorkspace {
        val old = existing("Art/existing", "original")
        val untouched = existing("untouched", "keep")
        val entries = listOf(stage("Art/existing", "replacement"), stage("new/asset", "new bytes"))
        assertThrows(IOException::class.java) {
            install(entries) { if (it == 1) throw IOException("simulated write failure") }
        }
        assertEquals("original", old.readText())
        assertFalse(File(assets, "new/asset").exists())
        assertEquals("keep", untouched.readText())
        assertTrue(File(transaction, "rollback-complete").isFile)
        assertFalse(File(transaction, "complete").exists())
        assertTrue(ExternalFileTransaction.safeToClean(transaction))
        assertFalse(assets.walkTopDown().any { it.name.startsWith(".sykepticals-") })
    }

    @Test fun completeTargetPreflightRejectsSymlinkBeforeOverwritingFirstAsset() = withWorkspace {
        val first = existing("first", "original")
        val outside = File(root, "outside").apply { mkdir() }
        val outsideFile = File(outside, "asset").apply { writeText("outside bytes") }
        Files.createSymbolicLink(File(assets, "linked").toPath(), outside.toPath())
        assertThrows(IllegalArgumentException::class.java) {
            install(listOf(stage("first", "replacement"), stage("linked/asset", "attack")))
        }
        assertEquals("original", first.readText())
        assertEquals("outside bytes", outsideFile.readText())
        assertTrue(File(transaction, "started").listFiles()!!.isEmpty())
        assertTrue(ExternalFileTransaction.safeToClean(transaction))
    }

    @Test fun stagedContentIsCheckedAgainAndOriginalRestoredOnMismatch() = withWorkspace {
        val original = existing("asset", "original")
        val entry = stage("asset", "expected")
        File(staging, "asset").writeText("modified")
        assertThrows(IllegalArgumentException::class.java) { install(listOf(entry)) }
        assertEquals("original", original.readText())
        assertTrue(File(transaction, "rollback-complete").isFile)
    }

    @Test fun incompleteRollbackRetainsBackupsAndDoesNotFollowReplacementSymlink() = withWorkspace {
        existing("asset", "original")
        val outside = File(root, "outside").apply { writeText("outside bytes") }
        val error = assertThrows(IllegalStateException::class.java) {
            install(listOf(stage("asset", "replacement"))) {
                Files.delete(File(assets, "asset").toPath())
                Files.createSymbolicLink(File(assets, "asset").toPath(), outside.toPath())
                throw IOException("simulated path obstruction")
            }
        }
        assertTrue(error.message!!.contains("recovery files retained"))
        assertEquals("original", File(transaction, "backup/0").readText())
        assertEquals("outside bytes", outside.readText())
        assertFalse(ExternalFileTransaction.safeToClean(transaction))
        assertFalse(File(transaction, "rollback-complete").exists())
    }

    @Test fun oversizedExistingBackupsFailPreflightWithoutCopyingOrChangingAssets() = withWorkspace {
        val original = existing("large", "")
        RandomAccessFile(original, "rw").use { it.setLength(SafeArchive.MAX_BYTES + 1) }
        assertThrows(IllegalArgumentException::class.java) { install(listOf(stage("large", "replacement"))) }
        assertEquals(SafeArchive.MAX_BYTES + 1, original.length())
        assertTrue(File(transaction, "backup").listFiles()!!.isEmpty())
        assertTrue(File(transaction, "started").listFiles()!!.isEmpty())
    }

    @Test fun growthAfterPreflightDoesNotExpandBackupBudgetAndRollsBackEarlierWrites() = withWorkspace {
        val first = existing("first", "original first")
        val growing = existing("growing", "small")
        val entries = listOf(stage("first", "replacement first"), stage("growing", "replacement second"))
        assertThrows(IllegalArgumentException::class.java) {
            install(entries) { index ->
                if (index == 0) growing.writeText("changed by the game after preflight")
            }
        }
        assertEquals("original first", first.readText())
        assertEquals("changed by the game after preflight", growing.readText())
        assertTrue(File(transaction, "backup/1").length() <= "small".length)
        assertFalse(File(transaction, "started/1").exists())
        assertTrue(File(transaction, "rollback-complete").isFile)
        assertTrue(ExternalFileTransaction.safeToClean(transaction))
    }

    @Test fun deletionPreflightsAllPathsAndNeverFollowsLinksOrDeletesDirectories() = withWorkspace {
        val first = existing("first", "keep")
        val outside = File(root, "outside").apply { writeText("outside bytes") }
        Files.createSymbolicLink(File(assets, "linked").toPath(), outside.toPath())
        assertThrows(IllegalArgumentException::class.java) { engine.deleteAssets(listOf("first", "linked")) }
        assertTrue(first.exists())
        assertEquals("outside bytes", outside.readText())
        File(assets, "directory").mkdir()
        assertThrows(IllegalArgumentException::class.java) { engine.deleteAssets(listOf("first", "directory")) }
        assertThrows(IllegalArgumentException::class.java) { engine.deleteAssets(listOf("first", "../outside")) }
        assertTrue(first.exists())
        engine.deleteAssets(listOf("first", "missing"))
        assertFalse(first.exists())
        assertTrue(File(assets, "directory").isDirectory)
        assertTrue(Files.isSymbolicLink(File(assets, "linked").toPath()))
    }

    @Test fun unknownRecoveryStateAndSymlinkCompletionMarkersPreventCleanup() = withWorkspace {
        assertTrue(ExternalFileTransaction.safeToClean(transaction))
        val started = File(transaction, "started").apply { mkdir() }
        assertTrue(ExternalFileTransaction.safeToClean(transaction))
        File(started, "0").writeText("")
        assertFalse(ExternalFileTransaction.safeToClean(transaction))
        val outside = File(root, "outside-marker").apply { writeText("") }
        val complete = File(transaction, "complete")
        Files.createSymbolicLink(complete.toPath(), outside.toPath())
        assertFalse(ExternalFileTransaction.safeToClean(transaction))
        Files.delete(complete.toPath())
        val rolledBack = File(transaction, "rollback-complete")
        Files.createSymbolicLink(rolledBack.toPath(), outside.toPath())
        assertFalse(ExternalFileTransaction.safeToClean(transaction))
        Files.delete(rolledBack.toPath())
        File(started, "0").delete()
        started.delete()
        started.writeText("not a readable journal directory")
        assertFalse(ExternalFileTransaction.safeToClean(transaction))
        started.delete()
        Files.createSymbolicLink(started.toPath(), File(root, "missing").toPath())
        assertFalse(Files.notExists(started.toPath(), LinkOption.NOFOLLOW_LINKS))
        assertFalse(ExternalFileTransaction.safeToClean(transaction))
        complete.writeText("")
        assertTrue(ExternalFileTransaction.safeToClean(transaction))
    }
}
