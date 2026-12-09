package com.sykepticals.injector.root

import android.content.Context
import com.topjohnwu.superuser.Shell
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** No cached live shell: each explicit operation acquires root and closes it in finally. */
object RootAccess {
    @Volatile
    var state: String = "unknown"
        private set

    private val operationMutex = Mutex()

    suspend fun request(context: Context): String = withContext(Dispatchers.IO) {
        operationMutex.withLock {
            try {
                withShell(context) { }
            } catch (_: Exception) {
                // withShell records the real authorization result for the UI.
            }
            state
        }
    }

    suspend fun <T> run(context: Context, operation: (Shell) -> T): T = withContext(Dispatchers.IO) {
        // Keep this lock until the real shell job has finished, even when the UI is destroyed.
        // libsu's Future.cancel does not stop a running job, so it is deliberately not used.
        operationMutex.withLock { withShell(context, operation) }
    }

    private fun <T> withShell(context: Context, operation: (Shell) -> T): T {
        state = "unknown"
        val shell = try {
            Shell.Builder.create().setContext(context).setTimeout(20).build("su")
        } catch (error: Exception) {
            val causes = generateSequence<Throwable>(error) { it.cause }
                .mapNotNull { it.message }.joinToString(" ")
            state = when {
                "error=2" in causes || "No such file" in causes -> "unavailable"
                "timeout" in causes.lowercase() -> "error"
                else -> "denied"
            }
            throw IllegalStateException(
                if (state == "unavailable") "No su binary is available on this device"
                else "Root access was denied or could not be verified. Check your root manager.",
                error
            )
        }
        var authorized = false
        var operationFailure: Throwable? = null
        try {
            val identityOutput = mutableListOf<String>()
            val identityErrors = mutableListOf<String>()
            val identity = shell.newJob().add("/system/bin/id -u")
                .to(identityOutput, identityErrors).exec()
            if (!shell.isRoot || !identity.isSuccess || identity.out.lastOrNull()?.trim() != "0") {
                state = "denied"
                throw SecurityException("Root access was not granted")
            }
            state = "granted"
            authorized = true
            return operation(shell)
        } catch (error: Throwable) {
            operationFailure = error
            if (!authorized && state == "unknown") state = "error"
            throw error
        } finally {
            try {
                shell.close()
            } catch (closeError: Exception) {
                state = "error"
                if (operationFailure != null) operationFailure.addSuppressed(closeError)
                else throw closeError
            }
        }
    }

    fun execute(shell: Shell, script: File) {
        val output = mutableListOf<String>()
        val errors = mutableListOf<String>()
        val result = shell.newJob()
            .add("/system/bin/sh ${PathPolicy.quote(script.absolutePath)}")
            .to(output, errors)
            .exec()
        if (result.code < 0) state = "error"
        check(result.isSuccess) {
            val detail = result.err.takeLast(4).joinToString("; ").take(600)
            "Root file operation failed (${result.code})${if (detail.isBlank()) "" else ": $detail"}"
        }
    }
}
