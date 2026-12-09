# Sykepticals Injector

**An Android injector for Mobile Legends: Bang Bang, developed by Sykepticals.** Browse heroes and cosmetics, keep a collection of favorite skins, and apply asset packs through explicit Root or Shizuku authorization.

The interface, launcher icon and splash use a graphite and electric lime identity with a geometric S monogram. The Flutter UI and Android integration use the Sykepticals Injector name throughout.

## Install and authorize

Use an arm64 Android 8.0 or newer device. Install a supported Mobile Legends package for the same Android user, open the game once to download its resources, and fully close it before changing assets.

Install **Sykepticals Injector**, open **Setup**, and choose an access method:

| Method | Setup | Repair scope |
| --- | --- | --- |
| Root | Use a working `su` installation, tap **Request root access**, and approve in your root manager. | External and private repair markers, followed by reapplying tracked skins. |
| Shizuku | Install [Shizuku](https://shizuku.rikka.app/download/), start version 13 or newer, then tap **Request Shizuku access** and approve its dialog. | External repair marker only, followed by reapplying tracked skins. Private game markers are left intact. |

The selection is saved. Existing installations default to Root. Selecting Shizuku never falls back to a root shell. You can switch methods when authorization and file operations are idle.

Shizuku can be started through wireless debugging on Android 11 or newer, or using a computer on older versions; follow its [official setup guide](https://shizuku.rikka.app/guide/setup/). Wireless/ADB startup must be repeated after a device reboot. The **Open Shizuku** button opens the manager, or its official download page if it is not installed.

Magisk, KernelSU and APatch installations that expose a compatible `su` interface remain intended Root targets. Actual access to game assets depends on Android's storage mounts, SELinux and the device's vendor restrictions. Shizuku authorization does not override a platform denial, and the app reports operation failures. The app itself does not root the phone.

### Updating an existing installation

This is an update to the earlier root fork. Its historical Android application ID, `com.sykeptical.yuyu.root`, is deliberately retained. **Use the same persistent signing key** to install over that version and retain favorites, history, preferences and injected-file tracking. The new native namespace is `com.sykepticals.injector`; it does not change the app's storage identity.

The package remains separate from upstream Yuyu. Upstream and this app have separate tracking records, so take those records into account before using both against the same game's assets.

## Features and root behavior

- Hero catalog, favorites, skin-to-skin selection, cosmetics and injection history.
- Separate Root/Shizuku authorization, with visible missing, stopped, denied, unsupported and error states.
- Root shells and Shizuku user services used only for requested work and released after actual completion.
- Downloads and ZIP staging in the app's private cache.
- Privileged paths limited to the selected installed game's assets and known repair markers.
- Archive path, size, duplicate, conflict and CRC checks before privileged writes.
- Symlink rejection, fixed shell operations and regular-file-only cleanup.
- Per-file backups and rollback for reported installation failures.
- Tracking retained for retry when stale-file cleanup fails after a successful installation.

There is no idle privileged worker, boot receiver, repeating permission timer or background repository watcher in the app. Shizuku’s manager/server is a separate application; this app binds its own user service only while a file operation runs. The separate daily upstream check is a ChatGPT task and does not run on the phone.

**Advanced restore** means clearing the repair markers supported by the selected access method and reapplying tracked skins. It is not a complete backup of original game data. Clearing cosmetic status also does not restore original asset bytes.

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

Sykepticals Injector is maintained and rebranded by **Sykepticals**. It is derived from **Yuyu**, originally developed and maintained by **Dev Sunrey**, at [groovyrey/yuyu](https://github.com/groovyrey/yuyu). The original root-port baseline is upstream commit [`ad12524d21f31bd32f84b31b3e0c6fdde7a23667`](https://github.com/groovyrey/yuyu/commit/ad12524d21f31bd32f84b31b3e0c6fdde7a23667), version `5.1.2+17`. Root access uses [libsu core 6.0.0](https://github.com/topjohnwu/libsu/tree/6.0.0); the optional Shizuku integration uses the [official Shizuku API](https://github.com/RikkaApps/Shizuku-API).

Original project attribution is preserved. The upstream baseline has no license file; this fork does not invent a license for upstream code. Third-party dependencies retain their own license terms.

See [ROOT_PORT.md](ROOT_PORT.md) for privilege boundaries, recovery limits, update maintenance and device acceptance checks. Editable launcher artwork and color specifications are in [android/branding](android/branding).

## Offline mode (1.2.0)

The first successful fetch saves the hero and cosmetic catalogs in app-private persistent storage. Later visits load the last good copy without contacting Lumina. Pull to refresh when a connection to the origin is available; a failed refresh keeps the existing catalog. Images still use the normal artwork cache and may be missing offline.

Bookmark the skins you want, then use **Library > Save favorites offline** while the pack origin is reachable. No root or Shizuku request is made for that download-only action. Applying a validated saved pack makes no network request. Successfully downloaded skin, transform and cosmetic packs are retained in persistent storage, keyed by exact URL; Settings can clear them explicitly. The pack store has a 2 GiB quota and no timed expiry. Legacy temporary archives are not migrated because their names do not establish the download URL; download the desired packs once into the new store. Catalog refreshes and new downloads still require a reachable original HTTPS service. No proxy, insecure TLS fallback, or mirror is added. Offline saved data may become stale after game updates; refresh and use compatible packs. Game modifications remain subject to game rules.
