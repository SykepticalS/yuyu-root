package com.sykepticals.injector.root

import java.io.File
import java.nio.file.Files

/** Shared by archive inspection, extraction and privileged cleanup. */
object PathPolicy {
    fun relative(raw: String, directory: Boolean = false): String {
        require(raw.isNotEmpty() && raw.toByteArray(Charsets.UTF_8).size <= 2048) { "Invalid asset path length" }
        require(raw.none { it.code < 32 || it.code == 127 } && '\\' !in raw && ':' !in raw) {
            "Invalid character in asset path"
        }
        require(!raw.startsWith('/')) { "Absolute asset paths are forbidden" }
        val path = if (directory && raw.endsWith('/')) raw.dropLast(1) else raw
        require(path.isNotEmpty()) { "Empty asset path" }
        require(path.split('/').all { it.isNotEmpty() && it != "." && it != ".." && it.toByteArray(Charsets.UTF_8).size <= 255 }) {
            "Asset path traversal or empty component"
        }
        return path
    }

    fun relativeTo(root: File, file: File): String {
        val prefix = root.absolutePath.trimEnd('/') + "/"
        require(file.isAbsolute && file.absolutePath.startsWith(prefix)) { "Path is outside the allowed directory" }
        return relative(file.absolutePath.removePrefix(prefix))
    }

    /** A local app-owned path must not escape its root through a symbolic link. */
    fun localFile(root: File, file: File): File {
        val relative = relativeTo(root, file)
        var cursor = root
        require(!Files.isSymbolicLink(cursor.toPath())) { "Symbolic link cache root" }
        for (component in relative.split('/')) {
            cursor = File(cursor, component)
            require(!Files.isSymbolicLink(cursor.toPath())) { "Symbolic links are forbidden" }
        }
        val canonicalRoot = root.canonicalPath.trimEnd('/') + "/"
        require(file.canonicalPath.startsWith(canonicalRoot)) { "Cache path escaped its directory" }
        return file
    }

    /** POSIX single-quote escaping; input is data, never shell syntax. */
    fun quote(value: String): String {
        require(value.none { it == '\u0000' || it == '\n' || it == '\r' }) { "Invalid shell argument" }
        return "'" + value.replace("'", "'\"'\"'") + "'"
    }
}
