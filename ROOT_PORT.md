# Sykepticals Injector implementation notes

## Identity and upstream baseline

- Upstream: `https://github.com/groovyrey/yuyu`
- Baseline commit: `ad12524d21f31bd32f84b31b3e0c6fdde7a23667`
- Upstream version: `5.1.2+17`
- Product: **Sykepticals Injector**
- Developer: **Sykepticals**
- Rebrand version: `1.0.0+19` (arm64 split APK version code: 2019)
- Application ID: `com.sykeptical.yuyu.root`
- Android namespace: `com.sykepticals.injector`
- Flutter package: `sykepticals_injector`
- Native engine: `InjectorEngine`
- Flutter channels: `com.sykepticals.injector/engine` and `com.sykepticals.injector/lifecycle`
- Minimum Android API: 26
- Root library: `com.github.topjohnwu.libsu:core:6.0.0`

The app is developed and maintained under the Sykepticals identity. Original Yuyu / Dev Sunrey attribution is retained in the source documentation. The baseline repository has no license file; this fork does not invent a license for upstream code. Third-party libraries retain their own license terms.

## Rebrand and update continuity

The application ID remains exactly `com.sykeptical.yuyu.root`, and existing preference keys, cache locations and tracking records are retained. Changing the namespace and channel names updates implementation identifiers without changing Android's installed-app identity. The signed update must use the same persistent certificate as the installed root fork. The existing split-per-ABI build path is retained; source build number 19 yields arm64 version code 2019, following the earlier arm64 code 2018.

Native launcher artwork, themed adaptive icons and the splash share graphite `#0D1115`, lime `#C1F36B` and a geometric S mark. Source artwork is under `android/branding`. The native application label is **Sykepticals Injector**. Historical identifiers that define installed-app or stored-data identity are intentional compatibility details.

The rebrand changes names, artwork and the Flutter presentation. It does not expand privileges, change the supported-game list, alter the root transaction rules or introduce background checks.

## Privilege and operation lifetime

`RootAccess` serializes root operations through a mutex. Each operation builds an explicit `su` shell, verifies both libsu's root status and UID 0, runs only generated fixed operations, and closes the shell in `finally`. No shell is created to read `rootState`; it is a cached result. The user can request a fresh check, and each file mutation obtains fresh root authorization.

Blocking shell work runs on an I/O dispatcher. A Dart timeout is not used as a substitute for native cancellation: it would allow the UI to begin cleanup while a native write was still running. libsu job cancellation does not terminate its underlying commands. The mutex and private staging lifetime cover the actual job, not merely how long the caller waited. Root initialization has a timeout; filesystem commands are awaited to real completion.

The manifest declares no root service or Shizuku provider. Startup/resume refreshes installed-game metadata and cached status only. Network access is used for the catalog and downloads while the app is used, not an idle upstream watch.

## Filesystem boundary

The engine derives the external storage root for the current Android user and the game's private directory from `PackageManager`. It selects from the existing supported-package list. The Flutter caller cannot supply another target root.

Downloaded and inspected archives must be under `cacheDir/skin_cache`. Archive processing occurs without root in a new private transaction directory. Path rules reject absolute paths, traversal, empty/dot components, backslashes, colons, control characters and excessive lengths. The archive has a maximum of 10,000 entries, 200 MiB compressed/downloaded bytes and 512 MiB uncompressed bytes. Duplicate paths and file/directory collisions are refused. Actual extracted length and CRC must match.

Only after staging succeeds does the native code request root for installation. Shell scripts verify path components, refuse symlinks and non-regular destination files, preflight the entire batch, attempt to preserve existing file attributes where the filesystem supports them, and install using a temporary sibling plus rename. New paths receive game-accessible ownership/modes where supported; exact Unix metadata behavior depends on the device's storage implementation. The code does not recursively change existing game trees or change SELinux policy.

Cleanup accepts exact regular files below the selected assets directory. It never exposes recursive game-directory deletion. Repair-marker cleanup separately derives these exact paths:

- External `Android/data/<package>/files/dragon2017/config.ini`
- Private `files/dragon2017/config.ini`
- Private `files/dragon2017/assets/config.ini`

Missing marker files are harmless; permission and validation errors are surfaced. The duplicated upstream `dragon2017/dragon2017` path is corrected, and inaccessible private files are not filtered out with unprivileged existence checks.

## Failure handling and recovery limits

For normal shell/script failures, the installation script attempts to restore overwritten files and remove files created by that attempt. It retains backups if rollback is incomplete. Transaction directories live under `cacheDir/root_operations`; they are removed only when installation/rollback is confirmed or no file changes started.

This is not a crash journal or a full backup of game data. Process termination, power loss, concurrent game writes or a storage device failure can leave a partial transaction. Keep the game fully closed during injection. Cache can be reclaimed by Android, so retained transaction files are not a durable disaster-recovery backup. There is currently no automatic crash-recovery UI.

Component checks are best-effort filesystem validation, not a descriptor-relative `openat` implementation. A hostile process racing directory changes cannot be ruled out by check-then-use shell operations. No claim is made that this boundary protects against another root process. The app does not weaken SELinux to overcome a device-specific denial.

After successful installation, stale-file cleanup is a separate operation. If it fails, the UI preserves the new files, keeps old paths in its manifest for retry, and reports the issue. It does not delete the new skin merely because cleanup failed.

## Maintaining the fork

The user's daily ChatGPT task checks upstream commits, releases and maintainer notices. It prioritizes Android/game compatibility, security, corruption fixes and reported detection/ban issues, and links the actual changes. Maintainer claims about avoiding detection are not treated as verified guarantees.

For a relevant upstream update:

1. Compare it against the last reviewed upstream revision, including the code diff.
2. Merge or port it on an update branch while preserving root-only authorization, private staging and the path restrictions.
3. Run analysis, Flutter tests, native tests and the APK build.
4. Review root operations and any newly expanded filesystem access.
5. Use the same private signing key as the installed fork when producing an update, and verify that the final APK version code increases.
6. Preserve the Sykepticals Injector branding and the historical application ID when porting upstream changes.

The GitHub workflow publishes tagged releases only when all release signing secrets are configured. Unsigned release configuration fails the tagged run; ordinary branch/PR CI may build with a development key.

The scheduled task does not install APKs on the phone or blindly merge upstream code. A daily check can discover a change on its next run; it is not continuous monitoring.

## Device acceptance checks still required

Automated builds and host tests cannot establish real superuser-manager, Android FUSE, vendor ROM or game compatibility. On the intended rooted phone, verify:

1. Setup loads without a superuser prompt. Explicit authorization opens the root manager's prompt and reaches granted only for UID 0.
2. Denial, timeout and unavailable `su` leave operations disabled and permit a later retry.
3. Closing and reopening the app does not require starting Shizuku or enabling wireless debugging.
4. Inject a small known-good pack with the game closed; verify the game can read the replaced assets.
5. Revoke root and verify later operations fail visibly without deleting unrelated or previously restored assets.
6. Verify ordinary failure rollback and stale cleanup recovery using disposable test assets before relying on it for larger changes.
7. Verify that no root shell/service or app work continues after an operation has actually completed.

No device tests or MLBB anti-cheat/detection tests are implied by a successful build.
