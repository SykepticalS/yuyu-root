package com.sykepticals.injector.engine

import android.content.Context
import android.os.Environment
import android.os.Process
import com.sykepticals.injector.root.PathPolicy
import com.sykepticals.injector.root.RootAccess
import com.sykepticals.injector.root.RootScripts
import com.sykepticals.injector.root.SafeArchive
import com.sykepticals.injector.shizuku.PayloadPipe
import com.sykepticals.injector.shizuku.ShizukuAccess
import com.sykepticals.injector.shizuku.ShizukuTargetPolicy
import com.sykepticals.injector.shizuku.ValidatedPayload
import java.io.File
import java.io.FileOutputStream
import java.nio.file.Files
import java.util.UUID
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request

data class GameTarget(
    val packageName: String,
    val assetsDir: File,
    val dataDir: File,
    val uid: Int,
    val externalRoot: File,
    val privateRoot: File
)

object InjectorEngine {
    private lateinit var appContext: Context
    private val mutationMutex = Mutex()
    private val packMutex = Mutex()
    private const val OFFLINE_PACK_LIMIT = 2L * 1024 * 1024 * 1024
    private val client = OkHttpClient.Builder()
        .followSslRedirects(false)
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(120, TimeUnit.SECONDS)
        .callTimeout(5, TimeUnit.MINUTES)
        .build()

    fun init(context: Context) {
        appContext = context.applicationContext
        ShizukuAccess.init(appContext)
    }

    fun rootState(): String = RootAccess.state
    suspend fun requestRootAccess(): String = RootAccess.request(appContext)
    fun shizukuState(): String = ShizukuAccess.state
    suspend fun requestShizukuAccess(): String = ShizukuAccess.request()
    fun openShizuku(): Boolean = ShizukuAccess.openManager()
    fun refreshAccessState() = ShizukuAccess.refresh()
    fun setAccessChangedListener(listener: (() -> Unit)?) = ShizukuAccess.setOnChanged(listener)

    /** PackageManager and Android's current-user storage root are the trust boundary. */
    fun findGame(): GameTarget? {
        for (pkg in GamePackages.supported) {
            val info = runCatching { appContext.packageManager.getApplicationInfo(pkg, 0) }
                .getOrNull() ?: continue
            val external = Environment.getExternalStorageDirectory()
            val privateRoot = File(info.dataDir)
            return GameTarget(
                pkg,
                File(external, "Android/data/$pkg/files/dragon2017/assets"),
                File(privateRoot, "files/dragon2017/assets"),
                info.uid,
                external,
                privateRoot
            )
        }
        return null
    }

    private fun game(): GameTarget = findGame()
        ?: throw IllegalStateException("Mobile Legends is not installed for this Android user")

    private fun cacheFile(file: File): File =
        PathPolicy.localFile(File(appContext.filesDir, "skin_cache"), file)

    suspend fun downloadFile(url: String, destination: File): Boolean = withContext(Dispatchers.IO) {
        packMutex.withLock {
        val dest = cacheFile(destination)
        if (dest.isFile && runCatching { SafeArchive.verify(dest) }.isSuccess) return@withLock true
        val request = Request.Builder().url(url).build()
        require(request.url.isHttps) { "Asset downloads must use HTTPS" }
        check(dest.parentFile!!.isDirectory || dest.parentFile!!.mkdirs()) { "Cannot create skin cache" }
        val retained = dest.parentFile!!.listFiles()
            ?.filter { it != dest && it.name.endsWith(".zip") &&
                Files.isRegularFile(it.toPath(), java.nio.file.LinkOption.NOFOLLOW_LINKS) }
            ?.sumOf { it.length() } ?: 0L
        val remaining = minOf(SafeArchive.MAX_DOWNLOAD_BYTES, OFFLINE_PACK_LIMIT - retained)
        require(remaining > 0) { "Offline storage is full; clear downloaded packs in Settings" }
        val temporary = cacheFile(File(dest.parentFile, "${dest.name}.tmp"))
        try {
            client.newCall(request).execute().use { response ->
                check(response.isSuccessful) { "HTTP ${response.code}" }
                val body = response.body ?: error("Response body is empty")
                val expected = body.contentLength()
                require(expected <= remaining) { "Download exceeds the available offline storage or archive size limit" }
                var total = 0L
                FileOutputStream(temporary).use { output ->
                    body.byteStream().use { input ->
                        val buffer = ByteArray(64 * 1024)
                        while (true) {
                            val count = input.read(buffer)
                            if (count < 0) break
                            if (count == 0) continue
                            total += count
                            require(total <= remaining) { "Download exceeds the available offline storage or archive size limit" }
                            output.write(buffer, 0, count)
                        }
                    }
                }
                check(total > 0 && (expected < 0 || total == expected)) { "Download is empty or incomplete" }
                SafeArchive.verify(temporary)
                check(temporary.renameTo(dest)) { "Cannot save downloaded archive" }
            }
            true
        } finally {
            temporary.delete()
        }
        }
    }

    suspend fun listZipEntries(source: File): List<Pair<String, Long>> = withContext(Dispatchers.IO) {
        val zip = cacheFile(source)
        if (!zip.exists()) return@withContext emptyList()
        SafeArchive.verify(zip).map { it.name to it.size }
    }

    suspend fun unzip(source: File, target: File, accessMethod: AccessMethod = AccessMethod.ROOT) = withContext(Dispatchers.IO) {
        mutationMutex.withLock {
            val selected = game()
            require(target.absolutePath == selected.assetsDir.absolutePath) { "Unrecognized game asset target" }
            val zip = cacheFile(source)
            when (accessMethod) {
                AccessMethod.ROOT -> unzipRoot(zip, selected)
                AccessMethod.SHIZUKU -> unzipShizuku(zip, selected)
            }
        }
    }

    private suspend fun unzipRoot(zip: File, selected: GameTarget) {
        val operations = File(appContext.cacheDir, "root_operations")
        check(operations.isDirectory || operations.mkdirs()) { "Cannot create operation workspace" }
        val transaction = Files.createTempDirectory(operations.toPath(), "txn-").toFile()
        val staging = File(transaction, "new").apply { check(mkdir()) }
        File(transaction, "backup").apply { check(mkdir()) }
        val started = File(transaction, "started").apply { check(mkdir()) }
        try {
            // Complete validation and extraction before requesting root or touching game files.
            val files = SafeArchive.extract(zip, staging).map { it.name }
            val script = File(transaction, "install.sh")
            script.writeText(
                RootScripts.install(
                    selected.externalRoot,
                    PathPolicy.relativeTo(selected.externalRoot, selected.assetsDir),
                    selected.uid,
                    transaction,
                    files,
                    UUID.randomUUID().toString()
                )
            )
            RootAccess.run(appContext) { shell -> RootAccess.execute(shell, script) }
            check(File(transaction, "complete").isFile) { "Root operation did not confirm completion" }
        } finally {
            // Do not discard backups if a shell/process failure prevented rollback.
            val safeToClean = File(transaction, "complete").exists() ||
                File(transaction, "rollback-complete").exists() || started.listFiles()?.isEmpty() == true
            if (safeToClean) transaction.deleteRecursively()
        }
    }

    private fun requireShizukuStorage(selected: GameTarget) {
        require(selected.externalRoot.absolutePath == ShizukuTargetPolicy.externalRoot(Process.myUid()).absolutePath) {
            "Shizuku requires this Android user's emulated primary storage"
        }
    }

    private suspend fun unzipShizuku(zip: File, selected: GameTarget) {
        requireShizukuStorage(selected)
        val operations = File(appContext.cacheDir, "shizuku_operations")
        check(operations.isDirectory || operations.mkdirs()) { "Cannot create operation workspace" }
        val transaction = Files.createTempDirectory(operations.toPath(), "txn-").toFile()
        try {
            val staging = File(transaction, "new").apply { check(mkdir()) }
            // Validate the complete ZIP as the app before opening any privileged connection.
            val entries = SafeArchive.extract(zip, staging)
            ShizukuAccess.run { service ->
                PayloadPipe.transfer(
                    write = { ValidatedPayload.write(staging, entries, it) },
                    receive = { service.install(selected.packageName, it) }
                )
            }
        } finally {
            // Service-side recovery data is separate and survives an incomplete rollback.
            transaction.deleteRecursively()
        }
    }

    suspend fun deleteFiles(paths: List<File>, accessMethod: AccessMethod = AccessMethod.ROOT) = withContext(Dispatchers.IO) {
        mutationMutex.withLock {
            if (paths.isEmpty()) return@withLock
            require(paths.size <= SafeArchive.MAX_ENTRIES) { "Too many cleanup paths" }
            val selected = game()
            // Every path must be an asset below this exact installed game's assets root.
            val names = paths.map { PathPolicy.relativeTo(selected.assetsDir, it) }.distinct()
            when (accessMethod) {
                AccessMethod.ROOT -> {
                    val relative = paths.map { PathPolicy.relativeTo(selected.externalRoot, it) }.distinct()
                    runScript(RootScripts.deleteFiles(selected.externalRoot, relative))
                }
                AccessMethod.SHIZUKU -> {
                    requireShizukuStorage(selected)
                    ShizukuAccess.run { service ->
                        PayloadPipe.transfer(
                            write = { ValidatedPayload.writePaths(names, it) },
                            receive = { service.deleteFiles(selected.packageName, it) }
                        )
                    }
                }
            }
        }
    }

    suspend fun clearRepairMarkers(assetsDir: File, dataDir: File, accessMethod: AccessMethod = AccessMethod.ROOT) = withContext(Dispatchers.IO) {
        mutationMutex.withLock {
            val selected = game()
            require(assetsDir.absolutePath == selected.assetsDir.absolutePath &&
                dataDir.absolutePath == selected.dataDir.absolutePath) { "Unrecognized game target" }
            when (accessMethod) {
                AccessMethod.ROOT -> {
                    // Recompute known paths. Never accept an arbitrary private path from Flutter.
                    val externalMarker = File(selected.assetsDir.parentFile, "config.ini")
                    val privateMarkers = listOf("files/dragon2017/config.ini", "files/dragon2017/assets/config.ini")
                    val script = RootScripts.deleteFiles(
                        selected.externalRoot,
                        listOf(PathPolicy.relativeTo(selected.externalRoot, externalMarker))
                    ) + RootScripts.deleteFiles(selected.privateRoot, privateMarkers)
                    runScript(script)
                }
                AccessMethod.SHIZUKU -> {
                    requireShizukuStorage(selected)
                    ShizukuAccess.run { it.clearExternalRepairMarker(selected.packageName) }
                }
            }
        }
    }

    private suspend fun runScript(contents: String) = withContext(Dispatchers.IO) {
        val script = File.createTempFile("sykepticals-injector-", ".sh", appContext.cacheDir)
        try {
            script.writeText(contents)
            RootAccess.run(appContext) { shell -> RootAccess.execute(shell, script) }
        } finally {
            script.delete()
        }
    }
}
