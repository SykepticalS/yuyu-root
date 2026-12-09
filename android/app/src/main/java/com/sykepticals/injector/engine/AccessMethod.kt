package com.sykepticals.injector.engine

/** A backend is selected explicitly. An invalid selection must never acquire another privilege. */
enum class AccessMethod {
    ROOT, SHIZUKU;

    companion object {
        fun fromChannel(value: Any?): AccessMethod = when (value) {
            null, "root" -> ROOT // Compatibility with the original root-only channel.
            "shizuku" -> SHIZUKU
            else -> throw IllegalArgumentException("Unknown access method")
        }
    }
}
