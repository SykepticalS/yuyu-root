package com.sykepticals.injector

import android.app.Application
import rikka.shizuku.ShizukuProvider

class InjectorApplication : Application() {
    init {
        // Application construction precedes provider startup. Selecting Shizuku must not
        // automatically attach to a separate Sui/root backend when its manager is absent.
        ShizukuProvider.disableAutomaticSuiInitialization()
    }
}
