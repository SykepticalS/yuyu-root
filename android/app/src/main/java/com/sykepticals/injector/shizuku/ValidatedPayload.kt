package com.sykepticals.injector.shizuku

import com.sykepticals.injector.root.PathPolicy
import com.sykepticals.injector.root.SafeArchive
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.nio.ByteBuffer
import java.nio.charset.CodingErrorAction
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.StandardOpenOption
import java.util.zip.CRC32

/**
 * A bounded, versioned stream of already validated regular files. No ZIP parser runs in
 * the privileged process, and neither file bytes nor a large manifest travel in Binder parcels.
 */
object ValidatedPayload {
    private const val ASSET_MAGIC = 0x53494E4A
    private const val PATH_MAGIC = 0x53495054
    private const val VERSION = 1
    private const val MAX_PATH_BYTES = 2048

    data class Entry(val name: String, val size: Long, val crc: Long)

    private fun validate(entries: List<Entry>) {
        require(entries.size in 1..SafeArchive.MAX_ENTRIES) { "Invalid asset count" }
        val names = HashSet<String>()
        var total = 0L
        entries.forEach {
            PathPolicy.relative(it.name)
            require(names.add(it.name)) { "Duplicate asset path" }
            require(it.size in 0..SafeArchive.MAX_BYTES && it.crc in 0..0xffffffffL) {
                "Invalid asset metadata"
            }
            total += it.size
            require(total <= SafeArchive.MAX_BYTES) { "Asset payload exceeds the size limit" }
        }
        names.forEach { name ->
            var parent = name.substringBeforeLast('/', "")
            while (parent.isNotEmpty()) {
                require(parent !in names) { "Conflicting file and directory paths" }
                parent = parent.substringBeforeLast('/', "")
            }
        }
    }

    private fun DataOutputStream.path(name: String) {
        val bytes = PathPolicy.relative(name).toByteArray(Charsets.UTF_8)
        writeInt(bytes.size)
        write(bytes)
    }

    private fun DataInputStream.path(): String {
        val size = readInt()
        require(size in 1..MAX_PATH_BYTES) { "Invalid asset path length" }
        val bytes = ByteArray(size)
        readFully(bytes)
        val decoder = Charsets.UTF_8.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT)
        return PathPolicy.relative(decoder.decode(ByteBuffer.wrap(bytes)).toString())
    }

    fun write(staging: File, entries: List<SafeArchive.Entry>, output: OutputStream) {
        val manifest = entries.map { Entry(it.name, it.size, it.crc) }
        require(entries.none { it.directory }) { "Only regular files may be transferred" }
        validate(manifest)
        val stream = DataOutputStream(output)
        stream.writeInt(ASSET_MAGIC)
        stream.writeInt(VERSION)
        stream.writeInt(manifest.size)
        manifest.forEach {
            stream.path(it.name)
            stream.writeLong(it.size)
            stream.writeLong(it.crc)
        }
        manifest.forEach { entry ->
            val file = PathPolicy.localFile(staging, File(staging, entry.name))
            Files.newInputStream(file.toPath(), StandardOpenOption.READ, LinkOption.NOFOLLOW_LINKS).use { input ->
                copyExactly(input, stream, entry)
                require(input.read() == -1) { "Staged file changed after validation" }
            }
        }
        stream.flush()
    }

    /** Every manifest path is checked before creating the first staged file. */
    fun read(input: InputStream, staging: File): List<Entry> {
        require(staging.isDirectory && staging.listFiles()?.isEmpty() == true) { "Staging directory must be empty" }
        val stream = DataInputStream(input)
        require(stream.readInt() == ASSET_MAGIC && stream.readInt() == VERSION) { "Unsupported asset payload" }
        val count = stream.readInt()
        require(count in 1..SafeArchive.MAX_ENTRIES) { "Invalid asset count" }
        val entries = List(count) { Entry(stream.path(), stream.readLong(), stream.readLong()) }
        validate(entries)
        entries.forEach { entry ->
            val file = PathPolicy.localFile(staging, File(staging, entry.name))
            Files.createDirectories(file.parentFile!!.toPath())
            Files.newOutputStream(
                file.toPath(), StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE, LinkOption.NOFOLLOW_LINKS
            ).use { output -> copyExactly(stream, output, entry) }
        }
        require(stream.read() == -1) { "Unexpected trailing asset data" }
        return entries
    }

    private fun copyExactly(input: InputStream, output: OutputStream, entry: Entry) {
        var remaining = entry.size
        val crc = CRC32()
        val buffer = ByteArray(64 * 1024)
        while (remaining > 0) {
            val count = input.read(buffer, 0, minOf(buffer.size.toLong(), remaining).toInt())
            require(count >= 0) { "Truncated asset payload" }
            if (count == 0) continue
            output.write(buffer, 0, count)
            crc.update(buffer, 0, count)
            remaining -= count
        }
        require(crc.value == entry.crc) { "Asset CRC mismatch" }
    }

    fun writePaths(paths: List<String>, output: OutputStream) {
        require(paths.size in 1..SafeArchive.MAX_ENTRIES) { "Invalid cleanup count" }
        val validated = paths.map { PathPolicy.relative(it) }.distinct()
        val stream = DataOutputStream(output)
        stream.writeInt(PATH_MAGIC)
        stream.writeInt(VERSION)
        stream.writeInt(validated.size)
        validated.forEach { stream.path(it) }
        stream.flush()
    }

    fun readPaths(input: InputStream): List<String> {
        val stream = DataInputStream(input)
        require(stream.readInt() == PATH_MAGIC && stream.readInt() == VERSION) { "Unsupported cleanup payload" }
        val count = stream.readInt()
        require(count in 1..SafeArchive.MAX_ENTRIES) { "Invalid cleanup count" }
        val paths = List(count) { stream.path() }
        require(paths.toSet().size == paths.size) { "Duplicate cleanup path" }
        require(stream.read() == -1) { "Unexpected trailing cleanup data" }
        return paths
    }
}
