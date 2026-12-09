package com.sykepticals.injector.shizuku

import android.content.Context
import android.os.Binder
import android.os.ParcelFileDescriptor
import android.os.Process
import android.util.Log
import androidx.annotation.Keep
import com.sykepticals.injector.root.PathPolicy
import java.io.File
import java.nio.file.FileVisitResult
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.SimpleFileVisitor
import java.nio.file.attribute.BasicFileAttributes
import java.nio.file.attribute.PosixFilePermissions
import kotlin.system.exitProcess

/**
 * Shizuku instantiates this Binder with an application Context for the original caller's
 * Android user. It is deliberately not an Android Service or a general shell interface.
 */
@Keep
class ShizukuFileService @Keep constructor(private val context: Context) : IInjectorFileService.Stub() {
    private val ownerUid = context.applicationInfo.uid
    private val operationLock = Any()

    private fun checkCaller() {
        ShizukuTargetPolicy.requireCaller(ownerUid, Binder.getCallingUid())
        check(Process.myUid() == 0 || Process.myUid() == 2000) { "Unsupported Shizuku server identity" }
    }

    private fun files(packageName: String?): ExternalFileTransaction {
        val name = requireNotNull(packageName) { "Game package is required" }
        val installed = context.packageManager.getApplicationInfo(name, 0)
        ShizukuTargetPolicy.requireGame(ownerUid, name, installed.uid)
        return ExternalFileTransaction(ShizukuTargetPolicy.externalRoot(ownerUid), ShizukuTargetPolicy.assetsRelative(name))
    }

    private fun workspace(): File {
        val base = PathPolicy.localFile(File("/data"), File("/data/local/tmp"))
        check(Files.isDirectory(base.toPath(), LinkOption.NOFOLLOW_LINKS)) { "Shizuku staging storage is unavailable" }
        return Files.createTempDirectory(
            base.toPath(), "sykepticals-$ownerUid-",
            PosixFilePermissions.asFileAttribute(PosixFilePermissions.fromString("rwx------"))
        ).toFile()
    }

    private fun cleanWorkspace(directory: File) {
        // FileTreeWalk follows directory links; walkFileTree without FOLLOW_LINKS never does.
        Files.walkFileTree(directory.toPath(), object : SimpleFileVisitor<java.nio.file.Path>() {
            override fun visitFile(path: java.nio.file.Path, attributes: BasicFileAttributes): FileVisitResult {
                Files.delete(path)
                return FileVisitResult.CONTINUE
            }

            override fun postVisitDirectory(path: java.nio.file.Path, failure: java.io.IOException?): FileVisitResult {
                if (failure != null) throw failure
                Files.delete(path)
                return FileVisitResult.CONTINUE
            }
        })
    }

    private fun operation(block: () -> Unit) {
        checkCaller()
        synchronized(operationLock) {
            try {
                block()
            } catch (failure: Exception) {
                // IllegalStateException is public and is marshalled by Binder's exception protocol.
                throw IllegalStateException("Shizuku file operation failed: ${failure.message.orEmpty().take(800)}")
            }
        }
    }

    override fun install(packageName: String?, payload: ParcelFileDescriptor?) {
        requireNotNull(payload) { "Asset payload is required" }.use { descriptor ->
            operation {
                val target = files(packageName)
                val transaction = workspace()
                try {
                    val staging = Files.createDirectory(
                        File(transaction, "new").toPath(),
                        PosixFilePermissions.asFileAttribute(PosixFilePermissions.fromString("rwx------"))
                    ).toFile()
                    val entries = ParcelFileDescriptor.AutoCloseInputStream(descriptor).use {
                        ValidatedPayload.read(it, staging)
                    }
                    target.install(staging, entries, transaction)
                } finally {
                    if (ExternalFileTransaction.safeToClean(transaction)) {
                        runCatching { cleanWorkspace(transaction) }.onFailure {
                            // A completed commit must remain a success for the app's asset tracking.
                            // Retain any undeleted private workspace instead of misreporting its files.
                            Log.w("InjectorFiles", "Temporary operation files could not be fully removed", it)
                        }
                    }
                }
            }
        }
    }

    override fun deleteFiles(packageName: String?, paths: ParcelFileDescriptor?) {
        requireNotNull(paths) { "Cleanup paths are required" }.use { descriptor ->
            operation {
                val target = files(packageName)
                val names = ParcelFileDescriptor.AutoCloseInputStream(descriptor).use(ValidatedPayload::readPaths)
                target.deleteAssets(names)
            }
        }
    }

    override fun clearExternalRepairMarker(packageName: String?) = operation {
        val target = files(packageName)
        // Never touch private game storage, including when Shizuku itself is running as root.
        target.deleteFixedMarker(ShizukuTargetPolicy.markerRelative(requireNotNull(packageName)))
    }

    override fun destroy() {
        val caller = Binder.getCallingUid()
        if (caller != ownerUid && caller != 0 && caller != 2000) throw SecurityException("Unauthorized service teardown")
        // Shizuku's teardown is one-way. Do not exit while an accepted operation still writes.
        synchronized(operationLock) { exitProcess(0) }
    }
}
