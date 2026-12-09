package com.sykepticals.injector

import com.sykepticals.injector.engine.GameTarget
import com.sykepticals.injector.engine.AccessMethod
import com.sykepticals.injector.engine.InjectorEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : FlutterActivity() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** Notifies Flutter whenever the Activity resumes (e.g. user returns from Settings). */
    private var resumeEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.sykepticals.injector/lifecycle"
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                resumeEventSink = events
            }
            override fun onCancel(arguments: Any?) {
                resumeEventSink = null
            }
        })
        InjectorEngine.init(applicationContext)
        InjectorEngine.setAccessChangedListener { resumeEventSink?.success("accessChanged") }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.sykepticals.injector/engine"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "findGame" -> scope.launch {
                    runCatching { withContext(Dispatchers.IO) { InjectorEngine.findGame() } }
                        .onSuccess { result.success(gameToMap(it)) }
                        .onFailure { result.error("ENGINE", it.message, null) }
                }

                "rootState" -> result.success(InjectorEngine.rootState())

                "requestRootAccess" -> scope.launch {
                    runCatching { InjectorEngine.requestRootAccess() }
                        .onSuccess { result.success(it) }
                        .onFailure { result.error("ROOT", it.message, null) }
                }

                "shizukuState" -> result.success(InjectorEngine.shizukuState())

                "requestShizukuAccess" -> scope.launch {
                    runCatching { InjectorEngine.requestShizukuAccess() }
                        .onSuccess { result.success(it) }
                        .onFailure { result.error("SHIZUKU", it.message, null) }
                }

                "openShizuku" -> result.success(InjectorEngine.openShizuku())

                "downloadFile" -> scope.launch {
                    val url = call.argument<String>("url") ?: ""
                    val path = call.argument<String>("path") ?: ""
                    if (url.isBlank() || path.isBlank()) {
                        result.error("ARGS", "url and path are required", null)
                        return@launch
                    }
                    runCatching { InjectorEngine.downloadFile(url, File(path)) }
                        .onSuccess { result.success(it) }
                        .onFailure { result.error("DOWNLOAD", it.message, null) }
                }

                "unzip" -> scope.launch {
                    val source = call.argument<String>("source") ?: ""
                    val target = call.argument<String>("target") ?: ""
                    if (source.isBlank() || target.isBlank()) {
                        result.error("ARGS", "source and target are required", null)
                        return@launch
                    }
                    runCatching {
                        InjectorEngine.unzip(File(source), File(target), AccessMethod.fromChannel(call.argument<Any>("accessMethod")))
                    }
                        .onSuccess { result.success(true) }
                        .onFailure { result.error("UNZIP", it.message, null) }
                }

                "deleteFiles" -> scope.launch {
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    runCatching {
                        InjectorEngine.deleteFiles(paths.map(::File), AccessMethod.fromChannel(call.argument<Any>("accessMethod")))
                    }
                        .onSuccess { result.success(true) }
                        .onFailure { result.error("DELETE", it.message, null) }
                }

                "listZipEntries" -> scope.launch {
                    val path = call.argument<String>("path") ?: ""
                    if (path.isBlank()) {
                        result.error("ARGS", "path is required", null)
                        return@launch
                    }
                    runCatching {
                        InjectorEngine.listZipEntries(File(path))
                            .map { listOf<Any>(it.first, it.second) }
                    }
                        .onSuccess { result.success(it) }
                        .onFailure { result.error("ZIP", it.message, null) }
                }

                "clearRepairMarkers" -> scope.launch {
                    val assetsDir = call.argument<String>("assetsDir") ?: ""
                    val dataDir = call.argument<String>("dataDir") ?: ""
                    if (assetsDir.isBlank() || dataDir.isBlank()) {
                        result.error("ARGS", "assetsDir and dataDir are required", null)
                        return@launch
                    }
                    runCatching {
                        InjectorEngine.clearRepairMarkers(
                            File(assetsDir), File(dataDir), AccessMethod.fromChannel(call.argument<Any>("accessMethod"))
                        )
                    }
                        .onSuccess { result.success(true) }
                        .onFailure { result.error("MARKERS", it.message, null) }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        InjectorEngine.refreshAccessState()
        // Tell Flutter the app is in foreground so it can refresh cached permission state and the installed game.
        resumeEventSink?.success("resume")
    }

    override fun onDestroy() {
        resumeEventSink = null
        InjectorEngine.setAccessChangedListener(null)
        scope.cancel()
        super.onDestroy()
    }

    private fun gameToMap(game: GameTarget?): Map<String, String>? =
        game?.let {
            mapOf(
                "packageName" to it.packageName,
                "assetsDir" to it.assetsDir.absolutePath,
                "dataDir" to it.dataDir.absolutePath
            )
        }
}
