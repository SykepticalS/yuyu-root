package com.sykepticals.injector.shizuku

import android.os.ParcelFileDescriptor
import java.io.OutputStream
import java.util.concurrent.FutureTask

/** Ownership is explicit on both sides; there is never a private file path to reopen remotely. */
object PayloadPipe {
    fun <T> transfer(write: (OutputStream) -> Unit, receive: (ParcelFileDescriptor) -> T): T {
        val pipe = ParcelFileDescriptor.createReliablePipe()
        val reader = pipe[0]
        val writer = pipe[1]
        val writeTask = FutureTask<Unit> {
            val output = ParcelFileDescriptor.AutoCloseOutputStream(writer)
            try {
                write(output)
                output.flush()
            } catch (failure: Throwable) {
                runCatching { writer.closeWithError("Validated asset transfer failed") }
                throw failure
            } finally {
                output.close()
            }
        }
        val thread = Thread(writeTask, "injector-validated-transfer")
        var failure: Throwable? = null
        var started = false
        try {
            thread.start()
            started = true
            return receive(reader)
        } catch (error: Throwable) {
            failure = error
            throw error
        } finally {
            // If the service rejected the manifest, closing every reader releases a blocked writer.
            try {
                reader.close()
            } catch (closeError: Exception) {
                if (failure != null) failure.addSuppressed(closeError)
            }
            try {
                if (started) {
                    thread.join()
                    writeTask.get()
                }
            } catch (writeError: Exception) {
                if (failure != null) failure.addSuppressed(writeError) else throw writeError
            } finally {
                writer.close()
            }
        }
    }
}
