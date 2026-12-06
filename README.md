# Yuyu Root

A root-only fork of [groovyrey/yuyu](https://github.com/groovyrey/yuyu), originally developed and maintained by Dev Sunrey. The port starts from upstream commit [`ad12524d21f31bd32f84b31b3e0c6fdde7a23667`](https://github.com/groovyrey/yuyu/commit/ad12524d21f31bd32f84b31b3e0c6fdde7a23667), version `5.1.2+17`.

Yuyu browses MLBB heroes and cosmetics and applies downloaded asset packs. This fork replaces Shizuku with [libsu core 6.0.0](https://github.com/topjohnwu/libsu/tree/6.0.0) and requests root directly through the device's existing superuser manager.

## Requirements and setup

- Android 8.0 or newer, with a working `su` installation.
- A supported Mobile Legends package installed for the same Android user.
- Open the game once and let it download its resources, then fully close it.
- Install Yuyu Root, open **Setup & Restore**, tap **Request root access**, and grant access in your root manager.

Magisk, KernelSU and APatch installations that expose a compatible `su` interface are intended targets. Actual support depends on the device's storage mount and SELinux behavior; these combinations require device testing. This app does not root the phone.

The package ID is `com.sykeptical.yuyu.root`, so it installs separately from upstream Yuyu. Its favorites, history and injected-file tracking are separate. Do not alternate injectors against the same game assets without accounting for those separate records.

## What changed

- Removed Shizuku dependencies, provider, service, AIDL interfaces and setup instructions.
- Added explicit root authorization and useful unavailable/denied/error states.
- Opened root shells only for a requested authorization check or file operation, then closed them when the real operation completes.
- Removed all-files storage, wake-lock, boot, notification and foreground-service permissions. Downloads use the app's private cache.
- Restricted privileged destinations to the selected installed game's asset directory and a fixed list of repair markers derived from Android's package information.
- Validated archive paths, duplicates, file/directory conflicts, entry counts and sizes before extraction; verified extracted bytes against size and CRC before root writes.
- Rejected symlink targets and directory deletion; quoted every shell argument.
- Staged asset replacements with per-file backups and rollback on reported installation failure.
- Stopped Flutter from deleting raw archive paths after a failed or rejected extraction.
- Preserved newly installed files and tracked outstanding paths when stale-file cleanup fails, so a later injection can retry cleanup.

There is no persistent root service, boot receiver, repeating permission timer or background repository watcher in the app. The separate daily upstream check is a ChatGPT task and does not run on the phone.

## Existing features

The upstream hero catalog, favorites, skin-to-skin selection, cosmetics, downloading and injection history remain available. **Advanced restore** retains upstream's meaning: clear the known repair markers and reapply tracked skins. It is not a full backup of original game data. Cosmetic status clearing also is not restoration of original asset bytes.

Root access does not establish that a modification is undetectable or safe from account enforcement. This fork makes no anti-ban claim, and it has not been tested against MLBB's detection systems. Game data and skin assets remain the property of their respective owners.

## Build and validation

Use Flutter **3.47.9** (the last successful upstream build's SDK), Java 17, and the Android SDK. Keep the committed dependency lockfile. From the repository root:

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --target-platform android-arm64 --split-per-abi
cd android
./gradlew :app:testReleaseUnitTest --no-daemon
```

For automated/headless builds, set `CI=true` and `FLUTTER_SUPPRESS_ANALYTICS=true` before running Flutter. The workflow performs analysis, Flutter tests, an arm64 build, native tests, and uploads the APK with its SHA-256 digest.

Configure a persistent private signing key using `android/key.properties`, or the existing `ANDROID_KEYSTORE_B64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` GitHub Actions secrets. Never commit a keystore or its passwords. Without signing configuration, Gradle uses a development key; a later build with a different key cannot update an installed copy in place.

See [ROOT_PORT.md](ROOT_PORT.md) for the privilege boundary, recovery limits, upstream maintenance procedure and device acceptance checks.
