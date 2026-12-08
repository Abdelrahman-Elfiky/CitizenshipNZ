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
   - iOS (`AppDelegate.swift`): writes it to the App Group (`APP_GROUP_ID` build setting) UserDefaults and calls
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
- iOS: long-press the home screen -> + -> search "Citizenship" -> choose small, medium or large -> Add Widget.

## iOS project setup (committed; no manual Xcode steps)
- `Runner.xcodeproj` contains the `CitizenshipWidgetExtension` target. iPhone only. App minimum iOS 15.0, widget 16.0.
- Bundle ids `nz.citizenship.citizenshipnz` and `.CitizenshipWidget`, team `Z9MDK245VK` (Kiwilytics Ltd; the earlier
  personal team was `CXLQP3Z58G`), App Group
  `$(APP_GROUP_ID)` on both (now `group.nz.citizenship.citizenshipnz.company`, set once at project level; the earlier personal-team group was `group.nz.citizenship.citizenshipnz`) (`Runner/Runner.entitlements`, `CitizenshipWidgetExtension.entitlements`).
- The extension takes its version numbers from `Flutter/Generated.xcconfig`, so they always match the app.
- Keep `AvatarPicker.swift` separate from `AppDelegate.swift`: with the iOS 27.2 SDK a file importing both PhotosUI and
  WidgetKit cannot see any `PHPicker*` type.
- `tools/ios/install_widget.sh` was for the earlier setup, when the target existed only on one Mac; it is not needed now.
- The Simulator supports debug builds only (Flutter refuses release there); check release with a device build.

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

## iOS widget design
Small: progress ring with days left, expected date under it. Medium: ring, status, eligibility date, share of time
passed. Large: status, large ring, share of time passed, resident-since and eligibility dates. Plus a Lock Screen
rectangle. Same colours, states and tap destinations as Android.

Checked on the iOS 27.2 Simulator: small and large with real app data (eligible state). Not yet checked: medium, Lock
Screen, the other three states, and anything on a physical iPhone.

## iOS profile photo
`ios/Runner/AvatarPicker.swift` uses `PHPickerViewController` on channel `nz.citizenship/avatar` (`pick`, `prune`,
`resolve`). No photo permission is needed. Checked on the Simulator: choose a photo, 512x512 JPEG stored, still shown
after reinstalling over the app.
