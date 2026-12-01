# CitizenshipNZ (Flutter) - project notes for Claude

Native Flutter app (Android + iOS) recreating citizenshipnz.com as a personalised citizenship eligibility tracker.
Migrated from React Native (backup outside repo: `D:\nz-citizen-mobile-rn-backup`). Pinned toolchain (do not upgrade/downgrade without approval): **Flutter 3.50.1 stable** (framework revision `ae9b586f34`, 2026-11-18, engine `4d35714800`), **Dart 3.14.0**, DevTools 2.61.0, at `C:\src\flutter`. Pinned for FVM users in `.fvmrc`. `pubspec.yaml` has `sdk: ^3.5.4` (a minimum, not an exact pin), so the exact version lives in `.fvmrc` and here.

## Commands
- `flutter analyze` (must be clean), `flutter test` (70+ tests), `flutter build apk --release --no-pub --target-platform android-x64` (emulator).
- Emulator: AVD `Pixel_7_API_35`. **Use release builds on it** (debug JIT hangs on the launch screen). adb: `%LOCALAPPDATA%/Android/Sdk/platform-tools/adb.exe`.
- Android build: Flutter 3.50.1, AGP 9.3.1 / Gradle 9.5.0 / Kotlin 2.4.20 / Java 17 (already set); `kotlin.incremental=false` in android/gradle.properties because the pub cache is on C: and the project on D: (Kotlin incremental caches fail across drive letters). C: drive is nearly full; keep it free.
- Do NOT run `dart format lib` carelessly (it rewrites everything); never kill unrelated processes.

## Architecture (lib/)
- `app/`: app.dart (lifecycle refresh), router.dart (GoRouter + onboarding redirect), shell.dart (bottom nav, 5 tabs), theme/ (AppColors, AppText, AppTheme/AppRadii/AppSpace/AppShadows).
- `core/`: models/content.dart, services/content_repository.dart (assets/data/*.json), providers.dart, utils/ (links, blocks_util), widgets/ (design system: buttons, cards, controls, pages [StackPage/TabPage/TileGrid], progress, accordion, date_field, dialogs, motion [Reveal, PressScale]).
- `features/`: onboarding, dashboard, travel (history, planner), profile, calculator (ENGINE: models/presence.dart + services/dates.dart; trip_screen; calculator_state), checklist, practice_test, guides, faq, updates, about, citizenship_test, home (splash, learn hub).
- State: Riverpod. Persistence: SharedPreferences keys `cnz.profile.v1`, `cnz.calculator.v1`, `cnz.checklist.v1`.
- `eligibilityProvider` (dashboard/services/eligibility.dart) derives everything from saved visa date + trips via `findEarliestDate`. NEVER add a second calculation engine. `todayProvider` rolls at midnight / on resume.
- Tools: `tools/make_icons.js` (launcher icons), `tools/content/` (content crawl).

## Rules learned the hard way
- Don't use fixed-height/aspect-ratio grids (use `TileGrid`); tappable widgets need `Semantics(container: true, ...)`.
- Containers with `alignment:` expand to fill space (broke footer buttons once).
- Tests: `test/onboarding_flow_test.dart` includes a 320x640 + 1.3x text stress test for overflow.

## Redesign task (in progress) - status
See `docs/REDESIGN_PROGRESS.md` for the live checklist.

## Design decisions (round 2)
- Date entry is INLINE: `DateField` (core/widgets/date_field.dart) renders `WheelDateSelector` (core/widgets/wheel_date_picker.dart) directly on the page. No tap-to-open, no modal, no Confirm. Rules live in core/utils/wheel_date_logic.dart (`normalizeWheelDate`).
- Unset value = wheels rest on `initialPickerDate`, quiet window, `onChanged` fires on the first user roll. `compact: true` = 3 rows (trip screen). Trip return field's `minDate` = departure; selector auto-pushes the value forward when bounds change.
- Ring (core/widgets/progress.dart) uses a sweep gradient + glow. Flutter 3.24: no `withValues`; avoid overshoot curves on shadows.
- Release APK build takes ~17 min on this machine: build once at the end, in the background.

## Design decisions (round 3)
- Brand: user's official kiwi logo at tools/brand-src/kiwi-logo-2048.png (full-res source, not bundled; the app bundles assets/brand/kiwi-logo-512.png made by tools/make_logo_asset.js). `tools/make_icons.js` fits it by its smallest enclosing circle into the Android adaptive safe zone (radius 0.30 of the 108dp canvas), pure BLACK bird on a pure WHITE background (the logo is never recoloured); also writes legacy, iOS, and website favicons (docs/brand/). `AppColors.nav` is navy (0xFF0B1B33) everywhere.
- Residency date = full-screen `ImmersiveDateStage` (core/widgets/immersive_date_stage.dart) in onboarding and the Residency screen; trips use compact inline `DateField`.
- Countdown = dark `EligibilityHero` with stage colours (early/moderate/approaching/eligible/none), also reused on the onboarding results step.
- Emulator tips: `am kill` + monkey relaunch tests persistence; screenshots are black until the window has focus (wait for mCurrentFocus).

- Round 4: bottom nav is a navy floating bar (selected = brand capsule, inactive 0xFF9FB0CE); dashboard Quick actions = 2 navy primary tiles + 4 light tiles; estimate callout sits after the breakdown. In-app logo tile is white with the black kiwi (no tint).

## Design decisions (round 5: follow UI_UX_DESIGN_SPEC.md, it supersedes rounds 2-4 where they differ)
- Flat navy primary button with brand arrow chip (buttons.dart); flat white cards with 1px line, no card shadows; GroupedList/GroupedRow for list screens; one dark block per screen + navy floating nav (sliding capsule, journey icon set).
- Hero (eligibility_hero.dart): flat navy, solid ring, journey strip. Date stage: navy header + light wheel panel. Results: navy hero + rising light sheet. TripCard is now a compact row; TripGroups groups by year with swipe-delete + Undo (trip_actions.dart).
- Launcher icon: tools/make_icons.js uses "ink" so the logo's white eye is preserved; geometry radius 0.30; black on pure white.

## Performance (see docs/PERFORMANCE.md)
- Release: `flutter build appbundle --release --obfuscate --split-debug-info=build/symbols` (keep build/symbols per release). Content JSON is parsed on a worker isolate; wheels/ring/Reveal have RepaintBoundary; trip impact preview is cached.

## Home screen widget (see docs/WIDGETS.md)
- Flutter pushes a snapshot (lib/features/widget/widget_sync.dart) over channel `nz.citizenship/widget`; Android (widget/*.kt, RemoteViews) and iOS (ios/CitizenshipWidget, needs one-time Xcode target setup) only render it. No second eligibility engine. Gradle needs JAVA_HOME=D:/app project/android/jbr when run outside Flutter. JVM tests: `cd android && ./gradlew.bat :app:testDebugUnitTest`.
