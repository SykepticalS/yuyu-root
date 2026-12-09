# Sykepticals Injector

**An Android injector for Mobile Legends: Bang Bang, developed by Sykepticals.** Browse heroes and cosmetics, keep a collection of favorite skins, and apply asset packs through explicit root authorization.

The interface, launcher icon and splash use a graphite and electric lime identity with a geometric S monogram. The Flutter UI and Android integration use the Sykepticals Injector name throughout.

## Install and authorize

1. Use a rooted Android 8.0 or newer device with a working `su` interface.
2. Install a supported Mobile Legends package for the same Android user. Open the game once to download its resources, then fully close it.
3. Install **Sykepticals Injector** and use the app's root access controls to authorize it in your existing root manager.
4. Choose an asset pack and run the operation with the game closed.

Magisk, KernelSU and APatch installations that expose a compatible `su` interface are intended targets. Actual compatibility depends on the device's storage mounts and SELinux behavior and requires device testing. The app does not root the phone or require Shizuku.

### Updating an existing installation

This is an update to the earlier root fork. Its historical Android application ID, `com.sykeptical.yuyu.root`, is deliberately retained. **Use the same persistent signing key** to install over that version and retain favorites, history, preferences and injected-file tracking. The new native namespace is `com.sykepticals.injector`; it does not change the app's storage identity.

The package remains separate from upstream Yuyu. Upstream and this app have separate tracking records, so take those records into account before using both against the same game's assets.

## Features and root behavior

- Hero catalog, favorites, skin-to-skin selection, cosmetics and injection history.
- Root authorization with visible unavailable, denied and error states.
- Root shells opened for requested checks or operations and closed after the actual work completes.
- Downloads and ZIP staging in the app's private cache.
- Privileged paths limited to the selected installed game's assets and known repair markers.
- Archive path, size, duplicate, conflict and CRC checks before privileged writes.
- Symlink rejection, fixed shell operations and regular-file-only cleanup.
- Per-file backups and rollback for reported installation failures.
- Tracking retained for retry when stale-file cleanup fails after a successful installation.

There is no persistent root service, boot receiver, repeating permission timer or background repository watcher in the app. The separate daily upstream check is a ChatGPT task and does not run on the phone.

**Advanced restore** means clearing the known repair markers and reapplying tracked skins. It is not a complete backup of original game data. Clearing cosmetic status also does not restore original asset bytes.

Root access does not establish that a modification is undetectable or safe from account enforcement. This project makes no anti-ban claim and has not been tested against MLBB's detection systems. Game data and skin assets remain the property of their respective owners.

## Build and validate

Use Flutter **3.47.9**, Java 17 and the Android SDK. Keep the committed dependency lockfile. For automated or headless builds, set `CI=true` and `FLUTTER_SUPPRESS_ANALYTICS=true` before running Flutter.

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --target-platform android-arm64 --split-per-abi
cd android
./gradlew :app:testReleaseUnitTest --no-daemon
```

The **Build Sykepticals Injector** workflow analyzes the app, runs Flutter and native tests, builds arm64, and uploads `Sykepticals-Injector-<version>-arm64.apk` with its SHA-256 digest. Its artifacts are named `sykepticals-injector-apk` and `sykepticals-injector-native-tests`.

Preserve the split-per-ABI build method when producing updates. Flutter applies an ABI offset to the source build number; verify the final APK's version code exceeds that of the installed build.

### Release signing

Configure the persistent private signing key in `android/key.properties`, or set all four GitHub Actions secrets:

- `ANDROID_KEYSTORE_B64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Never commit the keystore or its passwords. A branch or pull-request build without signing secrets may use a development key for CI validation. **Tagged release workflows fail if release signing secrets are missing or incomplete**, and the release publishing step requires successful release signing configuration. A development-signed APK cannot update an installation signed with the persistent release key.

## Origin and maintenance

Sykepticals Injector is maintained and rebranded by **Sykepticals**. It is derived from **Yuyu**, originally developed and maintained by **Dev Sunrey**, at [groovyrey/yuyu](https://github.com/groovyrey/yuyu). The original root-port baseline is upstream commit [`ad12524d21f31bd32f84b31b3e0c6fdde7a23667`](https://github.com/groovyrey/yuyu/commit/ad12524d21f31bd32f84b31b3e0c6fdde7a23667), version `5.1.2+17`. Privileged access uses [libsu core 6.0.0](https://github.com/topjohnwu/libsu/tree/6.0.0).

Original project attribution is preserved. The upstream baseline has no license file; this fork does not invent a license for upstream code. Third-party dependencies retain their own license terms.

See [ROOT_PORT.md](ROOT_PORT.md) for privilege boundaries, recovery limits, update maintenance and device acceptance checks. Editable launcher artwork and color specifications are in [android/branding](android/branding).
