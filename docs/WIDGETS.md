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
Flutter: `lib/features/widget/widget_sync.dart`, `lib/app/app.dart`, `test/widget_snapshot_test.dart`.
Android: `android/app/src/main/kotlin/nz/citizenship/citizenshipnz/{MainActivity.kt, widget/*}`,
`res/layout/widget_{small,large}.xml`, `res/xml/countdown_widget_*_info.xml`, `res/drawable/widget_*.xml`,
`res/drawable-nodpi/widget_kiwi.png`, `res/values/widget_strings.xml`, `AndroidManifest.xml` (two receivers),
`android/app/build.gradle` (JUnit test dependency only), `android/app/src/test/.../WidgetStoreTest.kt`.
iOS: `ios/CitizenshipWidget/*` (SwiftUI widget, Info.plist, entitlements, asset catalog), `ios/Runner/AppDelegate.swift`,
`ios/Runner/Runner.entitlements`, `ios/Runner/Info.plist` (URL scheme `citizenshipnz`).
No new Flutter packages. The only new build dependency is `junit:junit:4.13.2` for JVM unit tests (not shipped).

## Add the widget to a phone
- Android: long-press the home screen -> Widgets -> CitizenshipNZ -> pick "Citizenship countdown" (compact or detailed).
  Open the app once so it can push your data; before that the widget says "Finish setup".
- iOS: long-press the home screen -> + -> search "Citizenship" -> choose small or medium -> Add Widget.

## iOS one-time Xcode setup (required: the Xcode project file was not edited by hand)
The Swift sources exist but the extension target must be created in Xcode (macOS), because adding a target means
editing `Runner.xcodeproj`, which cannot be done reliably outside Xcode:
1. Open `ios/Runner.xcworkspace`. File -> New -> Target -> Widget Extension. Name it `CitizenshipWidget`, untick
   "Include Live Activity" and "Include Configuration App Intent". Set its deployment target to iOS 14.0 or later
   (the app itself may stay on 12.0).
2. Delete the generated Swift files and use the existing `ios/CitizenshipWidget/CitizenshipWidget.swift`,
   `Info.plist`, `CitizenshipWidget.entitlements` and `Assets.xcassets` (add them to the extension target only).
3. Signing & Capabilities: add "App Groups" with `group.nz.citizenship.citizenshipnz` to BOTH the Runner target
   (use `ios/Runner/Runner.entitlements`) and the CitizenshipWidget target (use its entitlements file). The group
   must also exist in your Apple developer account.
4. Make sure the extension's bundle id is `nz.citizenship.citizenshipnz.CitizenshipWidget` and that Runner embeds the
   extension ("Embed Foundation Extensions"). Then `flutter build ios` / run from Xcode.

## Test status
Verified here: Flutter unit tests of the snapshot mapping (`test/widget_snapshot_test.dart`); Android JVM unit tests of
the widget's date logic (`WidgetStoreTest`: leap years, last day, eligibility boundary, states, clamping); the Android
app compiles and builds with the widgets in the manifest. See the final report for what was and was not run on a device.
Not verified: anything on iOS (no macOS/Xcode available); Android launcher rendering on a physical phone.
