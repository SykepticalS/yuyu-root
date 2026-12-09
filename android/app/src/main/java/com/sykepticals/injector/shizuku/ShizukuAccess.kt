package com.sykepticals.injector.shizuku

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.net.Uri
import android.os.DeadObjectException
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Parcel
import android.os.Process
import android.os.RemoteException
import java.util.concurrent.atomic.AtomicBoolean
import java.util.UUID
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import rikka.shizuku.Shizuku

/** Permission observation does not bind a user service. Each real mutation owns one binding. */
object ShizukuAccess {
    const val MANAGER_PACKAGE = "moe.shizuku.privileged.api"
    private const val BIND_TIMEOUT_MS = 30_000L
    private const val PERMISSION_TIMEOUT_MS = 120_000L

    @Volatile var state: String = "not_running"
        private set
    @Volatile private var onChanged: (() -> Unit)? = null
    private val main = Handler(Looper.getMainLooper())
    private val operationMutex = Mutex()
    private lateinit var context: Context
    private var initialized = false
    private var permissionDenied = false
    private var permissionRequestCode = 40_000
    private var pendingPermission: CompletableDeferred<String>? = null
    private var permissionListener: Shizuku.OnRequestPermissionResultListener? = null
    private var pendingConnection: CompletableDeferred<IInjectorFileService>? = null

    private val receivedListener = Shizuku.OnBinderReceivedListener {
        permissionDenied = false
        refresh()
    }
    private val deadListener = Shizuku.OnBinderDeadListener {
        refresh()
        finishPermission(state)
        pendingConnection?.completeExceptionally(DeadObjectException())
    }

    fun init(appContext: Context) {
        if (initialized) return
        context = appContext.applicationContext
        initialized = true
        Shizuku.addBinderDeadListener(deadListener)
        Shizuku.addBinderReceivedListenerSticky(receivedListener)
        refresh()
    }

    fun setOnChanged(listener: (() -> Unit)?) { onChanged = listener }

    private fun publish(next: String) {
        if (state == next) return
        state = next
        if (Looper.myLooper() == Looper.getMainLooper()) onChanged?.invoke()
        else main.post { onChanged?.invoke() }
    }

    private fun managerInstalled(): Boolean = try {
        context.packageManager.getApplicationInfo(MANAGER_PACKAGE, 0)
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    /** Called by lifecycle/binder/permission events; a channel state read returns only [state]. */
    fun refresh() {
        if (!initialized) return
        val next = try {
            val installed = managerInstalled()
            val alive = Shizuku.pingBinder()
            val supported = alive && !Shizuku.isPreV11() && Shizuku.getVersion() >= 13 &&
                (Shizuku.getUid() == 0 || Shizuku.getUid() == 2000)
            val granted = supported && !permissionDenied && Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
            ShizukuState.resolve(installed, alive, supported, granted, permissionDenied)
        } catch (_: Exception) {
            "error"
        }
        publish(next)
    }

    private fun finishPermission(result: String) {
        permissionListener?.let { Shizuku.removeRequestPermissionResultListener(it) }
        permissionListener = null
        val request = pendingPermission
        pendingPermission = null
        request?.complete(result)
    }

    suspend fun request(): String = withContext(Dispatchers.Main.immediate) {
        refresh()
        if (state in setOf("unavailable", "not_running", "unsupported", "error")) return@withContext state
        pendingPermission?.let { return@withContext it.await() }
        val request = CompletableDeferred<String>()
        val code = ++permissionRequestCode
        pendingPermission = request
        permissionListener = Shizuku.OnRequestPermissionResultListener { requestCode, grantResult ->
            if (requestCode == code && pendingPermission === request) {
                permissionDenied = grantResult != PackageManager.PERMISSION_GRANTED
                refresh()
                finishPermission(state)
            }
        }.also { Shizuku.addRequestPermissionResultListener(it) }
        try {
            // Always ask the server on an explicit tap, even if the SDK cached an older grant.
            // This completes through the asynchronous result listener, never a guessed grant.
            try {
                Shizuku.requestPermission(code)
            } catch (failure: Exception) {
                recordFailure(failure)
                finishPermission(state)
            }
            withTimeout(PERMISSION_TIMEOUT_MS) { request.await() }
        } catch (_: TimeoutCancellationException) {
            publish("error")
            state
        } finally {
            // A dismissed Activity or lost permission dialog cannot strand a future request.
            // An older callback cannot finish a newer request because it also checks identity.
            if (pendingPermission === request) finishPermission("error")
        }
    }

    fun openManager(): Boolean = try {
        val intent = context.packageManager.getLaunchIntentForPackage(MANAGER_PACKAGE)
            ?: Intent(Intent.ACTION_VIEW, Uri.parse("https://shizuku.rikka.app/download/"))
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: Exception) {
        false
    }

    private fun recordFailure(failure: Throwable) {
        val causes = generateSequence(failure) { it.cause }.toList()
        when {
            causes.any { it is SecurityException } -> {
                permissionDenied = true
                refresh()
            }
            causes.any { it is DeadObjectException } -> {
                refresh()
                if (state == "granted") publish("error")
            }
            causes.any { it is RemoteException || it is TimeoutCancellationException } -> publish("error")
            else -> refresh() // A denied asset path is an I/O failure, not a new authorization grant.
        }
    }

    suspend fun <T> run(operation: (IInjectorFileService) -> T): T = withContext(Dispatchers.IO) {
        operationMutex.withLock {
            withContext(Dispatchers.Main.immediate) {
                refresh()
                check(state == "granted") { "Shizuku access is $state. Start Shizuku and authorize this app explicitly." }
            }
            // Cancellation may abandon a binding attempt, but cannot interrupt an accepted file transaction.
            withService(operation)
        }
    }

    private suspend fun <T> withService(operation: (IInjectorFileService) -> T): T {
        @Suppress("DEPRECATION")
        val version = context.packageManager.getPackageInfo(context.packageName, 0).versionCode
        val args = Shizuku.UserServiceArgs(ComponentName(context, ShizukuFileService::class.java))
            .daemon(false)
            // The user and one-operation nonce prevent a late teardown from hitting a newer bind.
            .tag("injector-files-${Process.myUid()}-${UUID.randomUUID()}")
            .version(version)
            .debuggable(false)
            .processNameSuffix("shizuku_files")
        val ready = CompletableDeferred<IInjectorFileService>()
        val accepting = AtomicBoolean(true)
        val connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
                if (!accepting.get()) {
                    // Teardown may have failed before this binding arrived. Its nonce belongs
                    // only to this completed/abandoned operation; never leave that worker idle.
                    if (binder != null) {
                        val data = Parcel.obtain()
                        try {
                            data.writeInterfaceToken(IInjectorFileService.DESCRIPTOR)
                            runCatching {
                                binder.transact(IBinder.FIRST_CALL_TRANSACTION + 16777114, data, null, IBinder.FLAG_ONEWAY)
                            }
                        } finally {
                            data.recycle()
                        }
                    }
                    return
                }
                if (binder == null || !binder.pingBinder()) {
                    ready.completeExceptionally(IllegalStateException("Shizuku file service did not start"))
                } else {
                    ready.complete(IInjectorFileService.Stub.asInterface(binder))
                }
            }

            override fun onServiceDisconnected(name: ComponentName?) {
                ready.completeExceptionally(DeadObjectException())
            }
        }
        var started = false
        var connected: IInjectorFileService? = null
        var failure: Throwable? = null
        try {
            withContext(Dispatchers.Main.immediate) {
                pendingConnection = ready
                started = true
                Shizuku.bindUserService(args, connection)
            }
            // Only service startup is timed. No mutation has been sent during this wait.
            val service = withTimeout(BIND_TIMEOUT_MS) { ready.await() }
            connected = service
            return withContext(NonCancellable + Dispatchers.IO) { operation(service) }
        } catch (error: Throwable) {
            failure = error
            withContext(NonCancellable + Dispatchers.Main.immediate) { recordFailure(error) }
            throw error
        } finally {
            accepting.set(false)
            var removeFailed = false
            withContext(NonCancellable + Dispatchers.Main.immediate) {
                if (pendingConnection === ready) pendingConnection = null
                if (started) {
                    try {
                        // The synchronous operation has actually returned before teardown begins.
                        Shizuku.unbindUserService(args, connection, true)
                    } catch (closeError: Exception) {
                        removeFailed = true
                        recordFailure(closeError)
                        if (failure != null) failure.addSuppressed(closeError)
                    } finally {
                        // API13.1.5's remove=true waits for process death to clear its callback cache.
                        // Explicitly detach that local connection before another operation can bind.
                        runCatching { Shizuku.unbindUserService(args, connection, false) }
                    }
                }
            }
            if (removeFailed && connected != null) {
                // If authorization was revoked during teardown, the service still accepts its
                // original caller's fixed destroy transaction. There are no outstanding writes here.
                withContext(NonCancellable + Dispatchers.IO) { runCatching { connected?.destroy() } }
            }
        }
    }
}
