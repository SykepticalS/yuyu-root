package com.sykepticals.injector.root

import java.io.File
import java.io.FileOutputStream
import java.util.zip.CRC32
import java.util.zip.ZipFile

/** ZIP bytes are always handled without root, into a new app-private directory. */
object SafeArchive {
    const val MAX_ENTRIES = 10_000
    const val MAX_BYTES = 512L * 1024 * 1024
    const val MAX_DOWNLOAD_BYTES = 200L * 1024 * 1024

    data class Entry(val name: String, val size: Long, val crc: Long, val directory: Boolean)

    private fun inspect(zip: ZipFile): List<Entry> {
        require(zip.size() in 1..MAX_ENTRIES) { "Archive entry count exceeds the limit or is empty" }
        val names = linkedMapOf<String, Entry>()
        var total = 0L
        val entries = zip.entries()
        while (entries.hasMoreElements()) {
            val entry = entries.nextElement()
            val name = PathPolicy.relative(entry.name, entry.isDirectory)
            require(!names.containsKey(name)) { "Duplicate archive path: $name" }
            require(entry.size >= 0 && entry.size <= MAX_BYTES) { "Invalid archive entry size" }
            require(entry.crc >= 0) { "Missing archive CRC" }
            require(!entry.isDirectory || entry.size == 0L) { "Directory entry contains data" }
            total += entry.size
            require(total <= MAX_BYTES) { "Archive exceeds the uncompressed size limit" }
            names[name] = Entry(name, entry.size, entry.crc, entry.isDirectory)
        }
        for (entry in names.values) {
            var parent = entry.name.substringBeforeLast('/', "")
            while (parent.isNotEmpty()) {
                require(names[parent]?.directory != false) { "Conflicting file and directory archive paths" }
                parent = parent.substringBeforeLast('/', "")
            }
        }
        require(names.values.any { !it.directory }) { "Archive has no asset files" }
        return names.values.toList()
    }

    fun inspect(source: File): List<Entry> {
        require(source.isFile && source.length() in 1..MAX_DOWNLOAD_BYTES) { "Archive is missing, empty or too large" }
        return ZipFile(source).use(::inspect)
    }

    /** Verify every file's bytes and CRC without extracting or acquiring
     * elevated access. A corrupt offline pack must never be treated as ready. */
    fun verify(source: File): List<Entry> {
        require(source.isFile && source.length() in 1..MAX_DOWNLOAD_BYTES) { "Archive is missing, empty or too large" }
        return ZipFile(source).use { zip ->
            val entries = inspect(zip).filter { !it.directory }
            var total = 0L
            val buffer = ByteArray(64 * 1024)
            for (entry in entries) {
                var read = 0L
                val crc = CRC32()
                zip.getInputStream(zip.getEntry(entry.name)).use { input ->
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        if (count == 0) continue
                        read += count
                        total += count
                        require(read <= entry.size && total <= MAX_BYTES) { "Archive expands beyond its declared size" }
                        crc.update(buffer, 0, count)
                    }
                }
                require(read == entry.size && crc.value == entry.crc) { "Archive size or CRC check failed: ${entry.name}" }
            }
            entries
        }
    }

    fun extract(source: File, staging: File): List<Entry> {
        require(source.isFile && source.length() in 1..MAX_DOWNLOAD_BYTES) { "Archive is missing, empty or too large" }
        require(staging.isDirectory && staging.listFiles()?.isEmpty() == true) { "Staging directory must be empty" }
        return ZipFile(source).use { zip ->
            // Validate every path before creating even the first staged file.
            val entries = inspect(zip)
            var total = 0L
            for (entry in entries.filter { !it.directory }) {
                val target = PathPolicy.localFile(staging, File(staging, entry.name))
                check(target.parentFile!!.isDirectory || target.parentFile!!.mkdirs()) { "Cannot create staging directory" }
                var written = 0L
                val crc = CRC32()
                zip.getInputStream(zip.getEntry(entry.name)).use { input ->
                    FileOutputStream(target).use { output ->
                        val buffer = ByteArray(64 * 1024)
                        while (true) {
                            val count = input.read(buffer)
                            if (count < 0) break
                            if (count == 0) continue
                            written += count
                            total += count
                            require(written <= entry.size && total <= MAX_BYTES) { "Archive expands beyond its declared size" }
                            crc.update(buffer, 0, count)
                            output.write(buffer, 0, count)
                        }
                    }
                }
                require(written == entry.size && crc.value == entry.crc) { "Archive size or CRC check failed: ${entry.name}" }
            }
            entries.filter { !it.directory }
        }
    }
}
