package com.sykepticals.injector.shizuku

/** Pure precedence rules; a previous grant cannot survive binder death or manager removal. */
object ShizukuState {
    fun resolve(
        managerInstalled: Boolean,
        binderAlive: Boolean,
        supported: Boolean,
        permissionGranted: Boolean,
        explicitlyDenied: Boolean = false
    ): String = when {
        !managerInstalled -> "unavailable"
        !binderAlive -> "not_running"
        !supported -> "unsupported"
        permissionGranted -> "granted"
        explicitlyDenied -> "denied"
        else -> "permission_required"
    }
}
