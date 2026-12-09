package com.sykepticals.injector.shizuku;

import android.os.ParcelFileDescriptor;

/** Fixed operations only. Payloads contain relative paths and bounded validated file bytes. */
interface IInjectorFileService {
    void install(String packageName, in ParcelFileDescriptor payload) = 0;
    void deleteFiles(String packageName, in ParcelFileDescriptor paths) = 1;
    void clearExternalRepairMarker(String packageName) = 2;

    // Reserved Shizuku UserService teardown transaction (code 16777115 on the wire).
    void destroy() = 16777114;
}
