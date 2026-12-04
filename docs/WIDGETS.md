# Home screen countdown widget

A native widget on Android (AppWidget + RemoteViews, Kotlin) and iOS (WidgetKit + SwiftUI). The Flutter app is the
single source of truth for eligibility; the widgets only render what it pushes.

## How data flows
1. `lib/features/widget/widget_sync.dart` maps the existing `EligibilityResult` (from `eligibilityProvider`, i.e. the
   existing engine) to a small snapshot: `status` (`pending | eligible | none | missing`), `earliestIso`, `visaIso`,
   `daysLeft`, `progress` (the same `eligibilityProgress` the dashboard uses). It adds no calculation of its own.
2. `lib/app/app.dart` pushes a snapshot on first frame, on app resume, whenever the eligibility result changes
   (residency date or trips edited, midnight roll) and when onboarding completes.
3. Platform channel `nz.citizenship/widget`: `update(json)` and `consumeLaunchRoute()`.
   - Android (`MainActivity.kt`): saves the JSON in private SharedPreferences (`cnz_widget`) and redraws all widgets.
   - iOS (`AppDelegate.swift`): writes it to the App Group `group.nz.citizenship.citizenshipnz` UserDefaults and calls
     `WidgetCenter.reloadAllTimelines()`.
4. While the app is closed the widget keeps the day count correct using plain date subtraction against the device's
   local date (`WidgetStore.kt` / `makeEntry` in `CitizenshipWidget.swift`). When today reaches the engine's earliest
   date the widget shows "You're eligible!". Nothing else is recalculated natively.

## States
| State | Shown |
|---|---|
| pending | days left (large), expected date, progress ring, short message |
| eligible | "You're eligible!", open the app for details |
| none (engine found no date) | "No date yet", review trips |
| missing (not onboarded / no residency date) | "Finish setup", tap opens `/residency` (onboarding redirect if not onboarded) |

Tap: opens the app at `/dashboard` (or `/residency` when setup is incomplete). Android passes the route in an Intent
extra; iOS via `citizenshipnz://dashboard` and `citizenshipnz://residency`.

## Refresh behaviour (be realistic)
- Android: `updatePeriodMillis` = 30 minutes (the OS minimum; the OS may batch it, and battery saver can delay it), plus
  `DATE_CHANGED`, `TIME_SET`, `TIMEZONE_CHANGED` broadcasts so the number changes when the calendar day changes, plus an
  immediate redraw whenever the app pushes data. After a reboot the launcher re-binds widgets and `onUpdate` runs;
  the cached snapshot is used, so no app launch is needed.
- iOS: the timeline holds one entry per calendar day for 14 days (the number rolls over at midnight without waking the
  app), then WidgetKit reloads; the app also triggers a reload on every push. iOS decides the exact refresh time.
- No per-second updates are promised. No background services, alarms or wake locks are used.

## Android sizes
- Compact (about 2 x 1): `CountdownWidgetSmall`, layout `widget_small.xml`.
- Detailed (about 4 x 2): `CountdownWidgetLarge`, layout `widget_large.xml`; if the user shrinks it below roughly two
  rows it falls back to the compact layout. Both are resizable in both directions.

## Files
Flutter: `lib/features/widget/widget_sync.dart`, `lib/app/app.dart`, `test/widget_snapshot_test.dart`, `test/widget_route_test.dart`.
Android: `android/app/src/main/kotlin/nz/citizenship/citizenshipnz/{MainActivity.kt, widget/*}`,
`res/layout/widget_{small,large}.xml`, `res/xml/countdown_widget_*_info.xml`, `res/drawable/widget_*.xml`,
`res/drawable-nodpi/widget_kiwi.png`, `res/values/widget_strings.xml`, `AndroidManifest.xml` (two receivers),
`android/app/build.gradle` (JUnit test dependency only), `android/app/src/test/.../WidgetStoreTest.kt`.
iOS: `ios/CitizenshipWidget/*` (SwiftUI widget, Info.plist, entitlements, asset catalog), `ios/Runner/AppDelegate.swift`,
`ios/Runner/Runner.entitlements`, `ios/Runner/Info.plist` (URL scheme `citizenshipnz`), `ios/*/PrivacyInfo.xcprivacy`.
No new Flutter packages. The only new build dependency is `junit:junit:4.13.2` for JVM unit tests (not shipped).

## Add the widget to a phone
- Android: long-press the home screen -> Widgets -> CitizenshipNZ -> pick "Citizenship countdown" (compact or detailed).
  Open the app once so it can push your data; before that the widget says "Finish setup".
- iOS: long-press the home screen -> + -> search "Citizenship" -> choose small or medium -> Add Widget.

## iOS: Mac / Xcode checklist (nothing below has been done or tested; prepared on Windows)
`Runner.xcodeproj/project.pbxproj` was deliberately NOT edited on Windows. Everything here needs macOS + Xcode.
Current project facts (read from `project.pbxproj`): Runner `IPHONEOS_DEPLOYMENT_TARGET = 12.0`,
`TARGETED_DEVICE_FAMILY = "1,2"`, bundle id `nz.citizenship.citizenshipnz`, no widget target yet.

**Decisions**
- iPhone only for now (no iPad), portrait only. Widget extension deployment target: **iOS 16.0**. The app target may stay
  on its current deployment target unless Xcode requires otherwise.
- App Group: `group.nz.citizenship.citizenshipnz`. Bundle ids: Runner `nz.citizenship.citizenshipnz`, widget
  `nz.citizenship.citizenshipnz.CitizenshipWidget`.

**Steps**
1. Open `ios/Runner.xcworkspace`. Select the Runner target -> General -> Supported Destinations: keep **iPhone only**
   (this sets `TARGETED_DEVICE_FAMILY = 1`; remove iPad). `Info.plist` already lists portrait only for iPhone. (The
   `UISupportedInterfaceOrientations~ipad` key was left untouched; it is ignored once iPad is removed and can be deleted.)
2. File -> New -> Target -> Widget Extension, name `CitizenshipWidget`, untick "Include Live Activity" and "Include
   Configuration App Intent". Set the extension's **Minimum Deployments to iOS 16.0**.
3. Delete the generated Swift/asset files and add the existing ones from `ios/CitizenshipWidget/`
   (`CitizenshipWidget.swift`, `Info.plist`, `CitizenshipWidget.entitlements`, `Assets.xcassets`, `PrivacyInfo.xcprivacy`)
   to the extension target only. Point the target's Info.plist and entitlements build settings at those files.
4. Signing & Capabilities: select your team on BOTH targets (Runner and CitizenshipWidget). Add "App Groups" with
   `group.nz.citizenship.citizenshipnz` to both; use `ios/Runner/Runner.entitlements` for Runner and
   `CitizenshipWidget.entitlements` for the widget. The group must exist under your Apple developer account
   (Certificates, Identifiers & Profiles -> Identifiers -> App Groups) and both App IDs must have it enabled.
5. Embedding: Runner target -> General -> Frameworks, Libraries and Embedded Content (or Build Phases -> "Embed
   Foundation Extensions") must include `CitizenshipWidget.appex` with "Embed Without Signing" unchecked as Xcode sets it.
6. Privacy manifests: add `ios/Runner/PrivacyInfo.xcprivacy` to the Runner target and
   `ios/CitizenshipWidget/PrivacyInfo.xcprivacy` to the widget target (tick "Copy bundle resources"). Then Product ->
   Archive -> Generate Privacy Report and confirm no undeclared required-reason APIs (this also covers Flutter's own
   framework manifest, which could not be inspected on Windows).
7. Launch screen: `Base.lproj/LaunchScreen.storyboard` background is `#0B0B0C` (matches Android). Delete the app and
   reinstall once when testing: iOS caches launch screens.
8. Real iPhone test (not yet done): build and run; open the app (it pushes the first snapshot); add the widget; tap the
   widget with the app (a) killed, (b) in the background, (c) in the foreground, for both `citizenshipnz://dashboard`
   and `citizenshipnz://residency`; change the residency date and check the widget updates; check portrait lock.

**Deep links (iOS)**: a widget tap arrives as `citizenshipnz://<route>`. `AppDelegate` keeps it pending and, if the
Flutter engine is up, pushes it with `openRoute` to the Dart handler (`WidgetBridge.listenForRoutes`, iOS only). The route
is cleared natively only once Dart confirms it; otherwise Dart picks it up through `consumeLaunchRoute` on first frame or
resume. Only `dashboard` and `residency` are accepted. Android is unchanged (Intent extra + `consumeLaunchRoute`).

## Test status
Verified here: Flutter unit tests of the snapshot mapping (`test/widget_snapshot_test.dart`); Android JVM unit tests of
the widget's date logic (`WidgetStoreTest`: leap years, last day, eligibility boundary, states, clamping); the Android
app compiles and builds with the widgets in the manifest. See the final report for what was and was not run on a device.
Not verified: anything on iOS (no macOS/Xcode available); Android launcher rendering on a physical phone.

## iOS startup crash fix: UIScene and implicit engine (not yet built or tested on a Mac)

Changed: `ios/Runner/AppDelegate.swift` (plugins registered in `didInitializeImplicitFlutterEngine`; widget channel and deep links in `WidgetBridge`) and `ios/Runner/Info.plist` (`UIApplicationSceneManifest`, delegate class `FlutterSceneDelegate`, so no new file or `project.pbxproj` edit).

On the Mac:
1. `flutter --version` shows 3.50.1, then `flutter clean`, `flutter pub get`, `flutter build ios --debug`.
2. Check `git diff ios/` before and after: Flutter may itself update the Xcode project. Keep local signing, widget target, App Group and entitlement settings.
3. iPhone 11 (iOS 18.5), debug and release: app launches; saved data persists after relaunch; external links open.
4. Widget: it updates after changing the residency date.
5. Widget taps, for both dashboard and residency: app killed (cold start), app in background, app in foreground. Each must open the right screen, with no error page.
6. iOS 27 simulator: the app launches without the UIScene crash.

## iOS widget design and installing it into the Mac's target (not yet compiled or tested)

* `ios/CitizenshipWidget/CitizenshipWidget.swift` follows the Android widget: small = Android compact layout, medium = Android detailed layout; same colours, wording, states and tap destinations. Lock-screen rectangle kept. No large size.
* Differences iOS imposes: the system sets the corner radius and widget sizes; iOS uses its own font.
* `ios/CitizenshipWidget/CitizenshipWidgetBundle.swift` is the only `@main` and registers only `CitizenshipWidget`. Xcode's sample `CitizenshipWidgetControl.swift` (and any sample intent or live activity file) may stay in the target; it is no longer registered.
* Data is unchanged: App Group `group.nz.citizenship.citizenshipnz`, key `cnz.widget.snapshot`, kind `CitizenshipCountdown`, `citizenshipnz://dashboard|residency`.
* On the Mac, from the project folder: `git fetch origin`, then `git show origin/main:tools/ios/install_widget.sh | bash`. It copies the three items into the folder Xcode created, after backing it up; it does not edit the project file. Then clean, build, install, remove the old widget and add it again.
* Before a later `git pull` on the Mac, check `git status`: if the Xcode folder is `ios/CitizenshipWidget`, git may refuse to overwrite the untracked or modified widget files. Back them up first; do not reset the project.

## iOS profile photo (not yet compiled or tested on a Mac)
`AvatarPicker` in `ios/Runner/AppDelegate.swift` uses `PHPickerViewController` (iOS 14+) on channel
`nz.citizenship/avatar` (`pick`, `prune`, `resolve`). No photo permission or Info.plist key is needed. On the Mac, build,
then check: choose, cancel, swipe the picker away, replace, remove, restart, and install an update over the app.

## iOS layouts (not yet compiled or tested on a Mac)
The iOS widget no longer copies the Android layouts. Small: progress ring with days left, expected date under it.
Medium: ring, status, eligibility date, share of time passed. Large (new family, `systemLarge`): status, large ring,
share of time passed, resident-since and eligibility dates. The ring is time passed from residency start to the
engine's earliest date. Snapshot format, App Group, kind, deep links and timeline are unchanged; Android is unchanged.
On the Mac check small, medium, large and Lock Screen, in all four states, on a small and a large phone.
