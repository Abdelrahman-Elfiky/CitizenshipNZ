# Performance and size notes

## Release build commands
- Store upload (Play): `flutter build appbundle --release --obfuscate --split-debug-info=build/symbols`
- Sideload per ABI: `flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols`
- Keep `build/symbols` for every released version: it is needed to de-obfuscate crash stack traces. Do not commit it.

## Measured sizes (same source, before vs after this pass; Nov 2026, Flutter 3.24.4)
| Artifact | Before | After | Change |
|---|---|---|---|
| arm64-v8a APK | 8,968,583 B | 8,449,029 B | -519,554 B (-5.8%) |
| armeabi-v7a APK | 8,488,871 B | 7,909,643 B | -579,228 B (-6.8%) |
| x86_64 APK | 9,100,797 B | 8,568,714 B | -532,083 B (-5.8%) |
| AAB (all ABIs) | not built before the change | 21,830,569 B | n/a |

Where the bytes went (arm64, compressed, measured by diffing the two APKs):
- `libapp.so` 2,294,619 -> 1,831,243 B (-463 KB): `--obfuscate` (shorter symbols) plus split debug info.
- In-app logo: 2048 px PNG (62,129 B) replaced by a 512 px PNG (8,425 B), same artwork, sharp up to ~300 px on screen. The full-res source lives in `tools/brand-src/` and is only used by `tools/make_icons.js` / `tools/make_logo_asset.js`.
- `classes.dex` -2.5 KB only: R8 shrinking was already on by default for Flutter release builds. `minifyEnabled`/`shrinkResources` are now explicit in `android/app/build.gradle` with `proguard-rules.pro`, so the behaviour no longer depends on a default.
- Fixed costs that cannot be reduced here: `libflutter.so` ~5.0 MB (engine), Material Icons font already tree-shaken to ~12 KB, fonts 5 x ~43 KB (subsetting needs fonttools, not installed; potential saving under ~170 KB).

## Code changes for speed
- `ContentRepository.load()`: asset strings are read on the UI isolate, then ~650 KB of JSON is decoded and the content graph built on a worker isolate (`Isolate.run`), so it no longer lands on the splash animation's frames.
- `Reveal`, `ProgressRing` and the date wheels now sit in their own `RepaintBoundary`, so an animating fade/arc/wheel repaints only its own layer instead of the whole scroll content.
- Date wheels: while a wheel is rolling only the live preview updates; the parent (validation, trip impact preview) is told once the wheels settle.
- Trip screen: the "effect on your eligibility" preview runs the engine twice; it is now cached per input set instead of recomputed on every rebuild.
- Audited and found correct: all controllers/timers are disposed (`TodayNotifier`, quiz timer, animation controllers); no repeating animations; no unneeded background work; dependencies (`flutter_riverpod`, `go_router`, `shared_preferences`, `url_launcher`, `share_plus`) are all used.

## Engine cost (host VM, JIT, indicative only; not a phone)
`findEarliestDate` averaged 13-19 ms per call (8 trips: 18.6 ms; long absence: 17.3 ms; no trips: 13.3 ms). The calculation logic was NOT changed; callers were changed to call it less often.

## Not measured (be honest)
On-device startup time, frame rendering (gfxinfo), memory (meminfo) and DevTools profiles were not obtained: the Android emulator would not finish booting reliably in this environment, and no physical device was available. Scripts for this are kept out of the repo; to measure, install a release APK on a device and run `adb shell am start -W`, `adb shell dumpsys gfxinfo <pkg>` (reset, scroll, read) and `adb shell dumpsys meminfo <pkg>` before and after.
Also not verified on a device: that the R8/obfuscated release build launches (it builds and all 84 tests pass, but only a device run proves plugins survive shrinking).

## Ideas not done
- Font subsetting to Latin + Latin Extended-A (needs `pyftsubset`).
- Lazy list rendering for long lists (guides 37, FAQ 19) - currently built eagerly; cost is small.
- Deferred components: not worthwhile for a ~8 MB app with no large optional modules.
