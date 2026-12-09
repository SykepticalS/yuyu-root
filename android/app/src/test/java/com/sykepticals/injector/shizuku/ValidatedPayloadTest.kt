package com.sykepticals.injector.shizuku

import com.sykepticals.injector.root.SafeArchive
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import java.io.EOFException
import java.io.File
import java.nio.charset.CharacterCodingException
import java.nio.file.Files
import java.util.zip.CRC32
import org.junit.Assert.*
import org.junit.Test

class ValidatedPayloadTest {
    private data class Asset(
        val name: String,
        val bytes: ByteArray = byteArrayOf(),
        val size: Long = bytes.size.toLong(),
        val crc: Long = CRC32().apply { update(bytes) }.value
    )

    private fun frame(assets: List<Asset>, magic: Int = 0x53494E4A, version: Int = 1): ByteArray {
        val output = ByteArrayOutputStream()
        DataOutputStream(output).use { stream ->
            stream.writeInt(magic)
            stream.writeInt(version)
            stream.writeInt(assets.size)
            assets.forEach { asset ->
                val name = asset.name.toByteArray(Charsets.UTF_8)
                stream.writeInt(name.size)
                stream.write(name)
                stream.writeLong(asset.size)
                stream.writeLong(asset.crc)
            }
            assets.forEach { stream.write(it.bytes) }
        }
        return output.toByteArray()
    }

    private fun header(count: Int, pathBytes: ByteArray? = null, declaredPathSize: Int? = null): ByteArray {
        val output = ByteArrayOutputStream()
        DataOutputStream(output).use { stream ->
            stream.writeInt(0x53494E4A)
            stream.writeInt(1)
            stream.writeInt(count)
            if (pathBytes != null || declaredPathSize != null) {
                stream.writeInt(declaredPathSize ?: pathBytes!!.size)
                if (pathBytes != null) stream.write(pathBytes)
                stream.writeLong(0)
                stream.writeLong(0)
            }
        }
        return output.toByteArray()
    }

    private fun withWorkspace(test: (File, File) -> Unit) {
        val work = Files.createTempDirectory("validated-payload").toFile()
        try { test(work, File(work, "received").apply { check(mkdir()) }) }
        finally { work.deleteRecursively() }
    }

    @Test fun validFilesRoundTripWithNestedAndEmptyAssets() = withWorkspace { work, received ->
        val source = File(work, "source").apply { mkdir() }
        val assets = listOf(Asset("Art/android/skin.unity3d", "skin bytes".toByteArray()), Asset("empty"))
        assets.forEach { asset ->
            File(source, asset.name).apply { parentFile!!.mkdirs(); writeBytes(asset.bytes) }
        }
        val output = ByteArrayOutputStream()
        ValidatedPayload.write(source, assets.map { SafeArchive.Entry(it.name, it.size, it.crc, false) }, output)
        val entries = ValidatedPayload.read(ByteArrayInputStream(output.toByteArray()), received)
        assertEquals(assets.map { it.name }, entries.map { it.name })
        entries.zip(assets).forEach { (entry, asset) ->
            assertEquals(asset.size, entry.size)
            assertEquals(asset.crc, entry.crc)
            assertArrayEquals(asset.bytes, File(received, asset.name).readBytes())
        }
    }

    @Test fun allManifestPathsAreCheckedBeforeCreatingAnyStagedFile() = withWorkspace { work, received ->
        listOf("../escaped", "/absolute", "Art//skin", "Art/../skin", "Art\\skin").forEach { unsafe ->
            val payload = frame(listOf(Asset("valid", "new".toByteArray()), Asset(unsafe)))
            assertThrows(IllegalArgumentException::class.java) {
                ValidatedPayload.read(ByteArrayInputStream(payload), received)
            }
            assertTrue(received.listFiles()!!.isEmpty())
        }
        assertFalse(File(work, "escaped").exists())
    }

    @Test fun duplicatesAndAncestorConflictsFailDuringManifestPreflight() = withWorkspace { _, received ->
        listOf(
            listOf(Asset("valid"), Asset("valid")),
            listOf(Asset("valid"), Asset("Art"), Asset("Art/skin")),
            listOf(Asset("Art/skin"), Asset("Art"))
        ).forEach { assets ->
            assertThrows(IllegalArgumentException::class.java) {
                ValidatedPayload.read(ByteArrayInputStream(frame(assets)), received)
            }
            assertTrue(received.listFiles()!!.isEmpty())
        }
    }

    @Test fun declaredCountSizeAndCrcBoundsFailBeforeAllocationOrStaging() = withWorkspace { _, received ->
        listOf(0, -1, SafeArchive.MAX_ENTRIES + 1, Int.MAX_VALUE).forEach { count ->
            assertThrows(IllegalArgumentException::class.java) {
                ValidatedPayload.read(ByteArrayInputStream(header(count)), received)
            }
        }
        listOf(
            listOf(Asset("skin", size = -1)),
            listOf(Asset("skin", size = SafeArchive.MAX_BYTES + 1)),
            listOf(Asset("skin", crc = -1)),
            listOf(Asset("skin", crc = 0x1_0000_0000L)),
            listOf(Asset("first", size = SafeArchive.MAX_BYTES), Asset("second", size = 1))
        ).forEach { assets ->
            assertThrows(IllegalArgumentException::class.java) {
                ValidatedPayload.read(ByteArrayInputStream(frame(assets)), received)
            }
        }
        assertTrue(received.listFiles()!!.isEmpty())
    }

    @Test fun invalidProtocolPathEncodingAndTruncatedManifestAreRejected() = withWorkspace { _, received ->
        listOf(frame(listOf(Asset("skin")), magic = 0), frame(listOf(Asset("skin")), version = 2)).forEach { bytes ->
            assertThrows(IllegalArgumentException::class.java) {
                ValidatedPayload.read(ByteArrayInputStream(bytes), received)
            }
        }
        assertThrows(CharacterCodingException::class.java) {
            ValidatedPayload.read(ByteArrayInputStream(header(1, byteArrayOf(0xc3.toByte(), 0x28))), received)
        }
        listOf(0, -1, 2049, Int.MAX_VALUE).forEach { size ->
            assertThrows(IllegalArgumentException::class.java) {
                ValidatedPayload.read(ByteArrayInputStream(header(1, declaredPathSize = size)), received)
            }
        }
        assertThrows(EOFException::class.java) {
            ValidatedPayload.read(ByteArrayInputStream(header(1)), received)
        }
        assertTrue(received.listFiles()!!.isEmpty())
    }

    @Test fun badCrcTruncatedDataAndTrailingBytesNeverReturnAValidatedManifest() {
        val good = Asset("skin", "good bytes".toByteArray())
        listOf(
            frame(listOf(good.copy(crc = good.crc xor 1))),
            frame(listOf(good)).dropLast(1).toByteArray(),
            frame(listOf(good)) + byteArrayOf(1)
        ).forEach { bytes ->
            withWorkspace { _, received ->
                assertThrows(IllegalArgumentException::class.java) {
                    ValidatedPayload.read(ByteArrayInputStream(bytes), received)
                }
            }
        }
    }

    @Test fun writerRefusesChangedStagedFilesAndSymbolicLinks() = withWorkspace { work, received ->
        val source = File(work, "source").apply { mkdir() }
        val bytes = "original".toByteArray()
        val entry = SafeArchive.Entry("skin", bytes.size.toLong(), CRC32().apply { update(bytes) }.value, false)
        File(source, "skin").writeText("modified")
        assertThrows(IllegalArgumentException::class.java) {
            ValidatedPayload.write(source, listOf(entry), ByteArrayOutputStream())
        }
        File(source, "skin").delete()
        val outside = File(work, "outside").apply { writeBytes(bytes) }
        Files.createSymbolicLink(File(source, "skin").toPath(), outside.toPath())
        assertThrows(IllegalArgumentException::class.java) {
            ValidatedPayload.write(source, listOf(entry), ByteArrayOutputStream())
        }
        assertArrayEquals(bytes, outside.readBytes())
        assertTrue(received.listFiles()!!.isEmpty())
    }

    @Test fun cleanupPathTransferDeduplicatesAndRefusesUnsafeWireInput() {
        val output = ByteArrayOutputStream()
        ValidatedPayload.writePaths(listOf("Art/skin", "Art/skin", "empty"), output)
        assertEquals(listOf("Art/skin", "empty"), ValidatedPayload.readPaths(ByteArrayInputStream(output.toByteArray())))
        listOf(emptyList(), listOf("../outside"), List(SafeArchive.MAX_ENTRIES + 1) { "same" }).forEach { paths ->
            assertThrows(IllegalArgumentException::class.java) {
                ValidatedPayload.writePaths(paths, ByteArrayOutputStream())
            }
        }
        fun pathsFrame(paths: List<String>): ByteArray {
            val bytes = ByteArrayOutputStream()
            DataOutputStream(bytes).use { stream ->
                stream.writeInt(0x53495054)
                stream.writeInt(1)
                stream.writeInt(paths.size)
                paths.forEach { path ->
                    val encoded = path.toByteArray()
                    stream.writeInt(encoded.size)
                    stream.write(encoded)
                }
            }
            return bytes.toByteArray()
        }
        listOf(pathsFrame(listOf("same", "same")), pathsFrame(listOf("../outside")), output.toByteArray() + byteArrayOf(1)).forEach { bytes ->
            assertThrows(IllegalArgumentException::class.java) { ValidatedPayload.readPaths(ByteArrayInputStream(bytes)) }
        }
    }
}
