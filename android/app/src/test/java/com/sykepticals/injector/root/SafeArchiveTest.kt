package com.sykepticals.injector.root

import java.io.File
import java.nio.file.Files
import java.util.zip.CRC32
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import org.junit.Assert.*
import org.junit.Test

class SafeArchiveTest {
    private fun archive(file: File, items: List<Pair<String, String>>) {
        ZipOutputStream(file.outputStream()).use { out ->
            for ((name, text) in items) {
                val bytes = text.toByteArray()
                val entry = ZipEntry(name).apply {
                    method = ZipEntry.STORED
                    size = bytes.size.toLong()
                    compressedSize = size
                    crc = CRC32().apply { update(bytes) }.value
                }
                out.putNextEntry(entry)
                out.write(bytes)
                out.closeEntry()
            }
        }
    }

    private fun withWorkspace(test: (File, File, File) -> Unit) {
        val work = Files.createTempDirectory("safe-archive").toFile()
        try { test(work, File(work, "skin.zip"), File(work, "stage").apply { mkdir() }) }
        finally { work.deleteRecursively() }
    }

    @Test fun fullyExtractsValidArchiveAndReportsOnlyFiles() = withWorkspace { _, zip, stage ->
        archive(zip, listOf("Art/" to "", "Art/android/skin.unity3d" to "skin bytes"))
        val entries = SafeArchive.extract(zip, stage)
        assertEquals(listOf("Art/android/skin.unity3d"), entries.map { it.name })
        assertEquals("skin bytes", File(stage, "Art/android/skin.unity3d").readText())
    }

    @Test fun rejectsEveryPathBeforeExtractingFirstFile() = withWorkspace { work, zip, stage ->
        archive(zip, listOf("valid.unity3d" to "new", "../outside" to "bad"))
        assertThrows(IllegalArgumentException::class.java) { SafeArchive.extract(zip, stage) }
        assertTrue(stage.listFiles()!!.isEmpty())
        assertFalse(File(work, "outside").exists())
    }

    @Test fun rejectsConflictingFileAndDirectory() = withWorkspace { _, zip, stage ->
        archive(zip, listOf("Art" to "not a directory", "Art/skin.unity3d" to "bad"))
        assertThrows(IllegalArgumentException::class.java) { SafeArchive.extract(zip, stage) }
        assertTrue(stage.listFiles()!!.isEmpty())
    }

    @Test fun rejectsDuplicatesInCentralDirectory() = withWorkspace { _, zip, _ ->
        archive(zip, listOf("aa" to "one", "bb" to "two"))
        val bytes = zip.readBytes()
        for (i in 0 until bytes.lastIndex) {
            if (bytes[i] == 'b'.code.toByte() && bytes[i + 1] == 'b'.code.toByte()) {
                bytes[i] = 'a'.code.toByte(); bytes[i + 1] = 'a'.code.toByte()
            }
        }
        zip.writeBytes(bytes)
        assertThrows(IllegalArgumentException::class.java) { SafeArchive.inspect(zip) }
    }

    @Test fun verifiesCrcInsteadOfTrustingMetadata() = withWorkspace { _, zip, stage ->
        archive(zip, listOf("skin.unity3d" to "unique-payload"))
        val bytes = zip.readBytes()
        val needle = "unique-payload".toByteArray()
        val index = (0..bytes.size - needle.size).first { start -> needle.indices.all { bytes[start + it] == needle[it] } }
        bytes[index] = 'X'.code.toByte()
        zip.writeBytes(bytes)
        assertThrows(IllegalArgumentException::class.java) { SafeArchive.extract(zip, stage) }
    }

    @Test fun rejectsArchiveOverDeclaredLimit() = withWorkspace { _, zip, _ ->
        archive(zip, listOf("skin.unity3d" to "small"))
        val bytes = zip.readBytes()
        val central = (0..bytes.size - 4).first { bytes[it] == 0x50.toByte() && bytes[it + 1] == 0x4b.toByte() && bytes[it + 2] == 0x01.toByte() && bytes[it + 3] == 0x02.toByte() }
        val oversized = SafeArchive.MAX_BYTES + 1
        for (i in 0..3) bytes[central + 24 + i] = (oversized shr (8 * i)).toByte()
        zip.writeBytes(bytes)
        assertThrows(IllegalArgumentException::class.java) { SafeArchive.inspect(zip) }
    }
}
