package com.sykepticals.injector.shizuku

import com.sykepticals.injector.root.PathPolicy
import com.sykepticals.injector.root.SafeArchive
import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.NoSuchFileException
import java.nio.file.StandardCopyOption
import java.nio.file.StandardOpenOption
import java.nio.file.attribute.BasicFileAttributes
import java.nio.file.attribute.PosixFileAttributes
import java.nio.file.attribute.PosixFilePermissions
import java.util.UUID
import java.util.zip.CRC32

/** Fixed external-file operations, used by the Shizuku service. No process or command API is exposed. */
class ExternalFileTransaction(private val externalRoot: File, private val assetRelative: String) {
    init { PathPolicy.relative(assetRelative) }

    private fun attributes(file: File): BasicFileAttributes? = try {
        Files.readAttributes(file.toPath(), BasicFileAttributes::class.java, LinkOption.NOFOLLOW_LINKS)
    } catch (_: NoSuchFileException) {
        null
    }

    private fun checked(relative: String, regularLeaf: Boolean = true): File {
        val path = PathPolicy.relative(relative)
        var cursor = externalRoot
        val rootAttributes = attributes(cursor)
        require(rootAttributes?.isDirectory == true && !rootAttributes.isSymbolicLink) {
            "External storage is unavailable or is a symbolic link"
        }
        val parts = path.split('/')
        parts.forEachIndexed { index, part ->
            cursor = File(cursor, part)
            val attributes = attributes(cursor)
            require(attributes?.isSymbolicLink != true) { "Symbolic links are forbidden" }
            if (attributes != null) {
                require(if (index == parts.lastIndex && regularLeaf) attributes.isRegularFile else attributes.isDirectory) {
                    "Unexpected file or directory in asset path"
                }
            }
        }
        return cursor
    }

    private fun target(name: String): File = checked("$assetRelative/${PathPolicy.relative(name)}")

    private fun temporary(name: String, nonce: String, index: Int): File {
        val parent = name.substringBeforeLast('/', "")
        val shortName = ".sykepticals-$nonce-$index"
        return target(if (parent.isEmpty()) shortName else "$parent/$shortName")
    }

    private fun requireAbsent(file: File) {
        require(attributes(file) == null) { "Temporary asset path already exists" }
    }

    private fun ensureParents(name: String) {
        val parent = name.substringBeforeLast('/', "")
        if (parent.isEmpty()) return
        var path = assetRelative
        parent.split('/').forEach { part ->
            path += "/$part"
            val directory = checked(path, regularLeaf = false)
            if (attributes(directory) == null) Files.createDirectory(directory.toPath())
            require(attributes(directory)?.isDirectory == true) { "Cannot create asset directory" }
        }
    }

    private fun copyNew(
        source: File, destination: File, metadata: File? = source,
        expected: ValidatedPayload.Entry? = null, exactSize: Long? = null
    ) {
        val original = metadata?.let {
            Files.readAttributes(it.toPath(), PosixFileAttributes::class.java, LinkOption.NOFOLLOW_LINKS)
        }
        Files.newInputStream(source.toPath(), StandardOpenOption.READ, LinkOption.NOFOLLOW_LINKS).use { input ->
            Files.newOutputStream(
                destination.toPath(), StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE, LinkOption.NOFOLLOW_LINKS
            ).use { output ->
                val buffer = ByteArray(64 * 1024)
                val crc = CRC32()
                var total = 0L
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    if (count == 0) continue
                    total += count
                    require(total <= (expected?.size ?: exactSize ?: SafeArchive.MAX_BYTES)) { "Asset changed or exceeds the size limit" }
                    crc.update(buffer, 0, count)
                    output.write(buffer, 0, count)
                }
                if (expected != null) require(total == expected.size && crc.value == expected.crc) { "Staged asset changed" }
                if (exactSize != null) require(total == exactSize) { "Existing asset changed after preflight" }
            }
        }
        // External storage may synthesize these attributes. Never change global umask or ownership.
        Files.setPosixFilePermissions(destination.toPath(), original?.permissions() ?: PosixFilePermissions.fromString("rw-r--r--"))
        if (original != null) Files.setLastModifiedTime(destination.toPath(), original.lastModifiedTime())
    }

    private fun replace(source: File, destination: File) {
        Files.move(source.toPath(), destination.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING)
    }

    /** The caller has staged and CRC-checked all bytes before entering this transaction. */
    fun install(
        staging: File,
        entries: List<ValidatedPayload.Entry>,
        transaction: File,
        afterInstall: (Int) -> Unit = {}
    ) {
        require(entries.size in 1..SafeArchive.MAX_ENTRIES) { "Invalid asset count" }
        val assets = checked(assetRelative, regularLeaf = false)
        require(attributes(assets)?.isDirectory == true) { "Game assets are missing; open the game once first" }
        val nonce = UUID.randomUUID().toString()
        val backup = File(transaction, "backup").apply { check(mkdir()) }
        val started = File(transaction, "started").apply { check(mkdir()) }
        val changed = mutableListOf<Int>()
        val originalSizes = LongArray(entries.size) { -1L }
        try {
            // Complete path preflight before modifying any game asset.
            var backupBytes = 0L
            entries.forEachIndexed { index, entry ->
                val destination = target(entry.name)
                originalSizes[index] = attributes(destination)?.size() ?: -1L
                backupBytes += originalSizes[index].coerceAtLeast(0L)
                require(backupBytes <= SafeArchive.MAX_BYTES) { "Existing asset backups exceed the size limit" }
                requireAbsent(temporary(entry.name, nonce, index))
                val source = PathPolicy.localFile(staging, File(staging, entry.name))
                require(attributes(source)?.isRegularFile == true) { "Staged asset is not a regular file" }
            }
            // A forced Shizuku/server stop can bypass rollback. Keep the numeric backup mapping
            // in the private recovery directory before the first asset is changed.
            val manifest = buildString {
                append("# Sykepticals Injector Shizuku transaction v1\n")
                append("# assets\t${assets.absolutePath}\n")
                append("# index\told_size\tnew_size\tnew_crc32\tasset\n")
                entries.forEachIndexed { index, entry ->
                    append("$index\t${originalSizes[index]}\t${entry.size}\t${entry.crc}\t${entry.name}\n")
                }
            }
            Files.write(
                File(transaction, "manifest.tsv").toPath(), manifest.toByteArray(Charsets.UTF_8),
                StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE, LinkOption.NOFOLLOW_LINKS
            )
            entries.forEachIndexed { index, entry ->
                val destination = target(entry.name)
                val existing = attributes(destination) != null
                require(existing == (originalSizes[index] >= 0L)) { "Existing asset changed after preflight" }
                if (existing) copyNew(destination, File(backup, index.toString()), exactSize = originalSizes[index])
                File(started, index.toString()).writeText("")
                changed.add(index)
                ensureParents(entry.name)
                target(entry.name)
                val temporary = temporary(entry.name, nonce, index)
                requireAbsent(temporary)
                copyNew(
                    PathPolicy.localFile(staging, File(staging, entry.name)), temporary,
                    if (existing) File(backup, index.toString()) else null, entry
                )
                target(entry.name)
                replace(temporary, destination)
                afterInstall(index)
            }
            File(transaction, "complete").writeText("")
        } catch (failure: Throwable) {
            var rollbackFailed = false
            changed.asReversed().forEach { index ->
                try {
                    val entry = entries[index]
                    val destination = target(entry.name)
                    val temporary = temporary(entry.name, nonce, index)
                    Files.deleteIfExists(temporary.toPath())
                    val original = File(backup, index.toString())
                    if (attributes(original)?.isRegularFile == true) {
                        copyNew(original, temporary)
                        target(entry.name)
                        replace(temporary, destination)
                    } else {
                        target(entry.name)
                        Files.deleteIfExists(destination.toPath())
                    }
                } catch (rollbackError: Throwable) {
                    rollbackFailed = true
                    failure.addSuppressed(rollbackError)
                }
            }
            if (rollbackFailed) {
                throw IllegalStateException("Shizuku rollback incomplete; recovery files retained at ${transaction.absolutePath}", failure)
            }
            File(transaction, "rollback-complete").writeText("")
            throw failure
        }
    }

    fun deleteAssets(names: List<String>) {
        require(names.size in 1..SafeArchive.MAX_ENTRIES) { "Invalid cleanup count" }
        deleteRelative(names.map { "$assetRelative/${PathPolicy.relative(it)}" })
    }

    /** Only the service may supply a fixed known marker outside the asset directory. */
    fun deleteFixedMarker(relative: String) = deleteRelative(listOf(relative))

    private fun deleteRelative(paths: List<String>) {
        paths.forEach { checked(it) }
        paths.forEach { Files.deleteIfExists(checked(it).toPath()) }
    }

    companion object {
        fun safeToClean(transaction: File): Boolean {
            val started = File(transaction, "started")
            return Files.isRegularFile(File(transaction, "complete").toPath(), LinkOption.NOFOLLOW_LINKS) ||
                Files.isRegularFile(File(transaction, "rollback-complete").toPath(), LinkOption.NOFOLLOW_LINKS) ||
                Files.notExists(started.toPath(), LinkOption.NOFOLLOW_LINKS) ||
                (Files.isDirectory(started.toPath(), LinkOption.NOFOLLOW_LINKS) && started.listFiles()?.isEmpty() == true)
        }
    }
}
