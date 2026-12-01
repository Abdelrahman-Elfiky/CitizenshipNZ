# Redesign progress (premium UI pass)

Task: wheel date picker, UI polish, dashboard cards, floating bottom nav, button system, new launcher icon, animations, a11y.
Rules: keep engine/architecture; no new calculation logic; analyze clean; tests green.

- [x] 1. Wheel date picker (`core/widgets/wheel_date_picker.dart`, `core/utils/wheel_date_logic.dart`, used by `DateField`; tests `test/wheel_date_test.dart`)
- [x] 2. Launcher icon: `tools/make_icons.js` -> adaptive layers + monochrome + legacy + iOS set; preview `docs/app_icon_preview.png` (needs on-device check)
- [x] 3. Floating bottom nav (`app/shell.dart`)
- [x] 4. Button + card design system (buttons.dart, theme radii/shadows)
- [x] 5. Dashboard cards (icons, headers, message banner)
- [x] 6. analyze clean, 81 tests pass, release APK built + installed on emulator; launcher icon confirmed on emulator home screen. Remaining: manual emulator walkthrough (picker, trips, tabs), polish of non-dashboard screens, physical-device checks

## Round 2 (inline selector)
- [x] DateField is now an always-visible inline WheelDateSelector (no tap/modal); unset state until first roll; compact (3-row) on trip screen; return min = departure and auto-pushes forward. Sheet/`showWheelDatePicker` removed.
- [x] Tests updated (wheel_date_test, onboarding_flow_test); analyze clean.
- [ ] Polish pass: onboarding progress/header, dashboard ring, other screens
- [x] Release build installed; residency screen verified on emulator (wheels aligned, swipe selects date, readout updates). Still open: emulator pass over trips, other tabs, persistence; polish of History/Planner/Guides/Profile; README

## Round 3 (brand + immersive date + countdown)
- [x] Logo: assets/brand/kiwi-logo-2048.png (user's official kiwi). tools/make_icons.js renders adaptive layers (bg/fg/monochrome), legacy, iOS set, docs/app_icon_preview.png and website favicon set in docs/brand/ (favicon.ico/svg/png, apple-touch-icon, icon-192/512). No website source lives in this repo: copy docs/brand/* into the site.
- [x] Full-screen immersive date step: core/widgets/immersive_date_stage.dart (used by onboarding residency + Residency edit screen).
- [x] Countdown hero: dark card, stage-based gradient ring (early/moderate/approaching/eligible/none), dashboard/widgets/eligibility_hero.dart.
- [x] TripCard redesigned (left/returned columns, planned accent), welcome logo tile.
- [ ] Not done: Planner/Guides/Profile layout polish; emulator walkthrough of trips + persistence.
- [x] Emulator-verified (release build): kiwi launcher icon, welcome, full-screen residency step, trip screen wheels, dashboard hero, History, Planner trip card, persistence after force-stop.
- [x] Fixes made after that build (unverified on device): welcome logo tile left-aligned; compact wheels hide DAY/MONTH/YEAR labels (they overlapped numbers).
- [ ] Still open: Guides/Profile layout polish; the ring's start cap shows a small teal dot; dashboard header band is near-black vs navy hero.

## Round 5: implementing UI_UX_DESIGN_SPEC.md (order = spec section 13)
- [x] 9. Branding: make_icons.js uses ink (eye restored), radius 0.30 geometry, black on white. Regenerated.
- [x] 1-2. Tokens (navInactive, darkTrack), flat AppBar (light), SlideFade transitions, primary button = navy pill + arrow chip, flat cards, GroupedList/GroupedRow, flat solid ring, light TabPage header.
- [ ] 3. shell.dart (sliding capsule, icon set B, flat navy)  [tab crossfade not yet]
- [ ] 4. Dashboard hero journey strip, quick actions per 8.1, estimate note line
- [ ] 5. Date stage split layout + light wheels
- [ ] 6. Onboarding welcome/results/progress
- [ ] 7. TripRow + year groups + swipe delete/undo
- [ ] 8. Guides, Profile, Splash
- [ ] 10. Sweep remaining screens, grep gradients/glows, tests, build, emulator check
- [x] 3. shell.dart done (sliding capsule, set B icons, flat navy). [ ] tab crossfade still open
- [x] 4. Dashboard: hero flat + journey strip, quick actions (2 navy + 4 light), estimate one-liner, date kicker. Tests updated.
- [x] 5. Date stage: navy header (title, description, big live date) + light wheel panel (brandSoft band, short month names, item height 44); short screens scroll header+wheels together.
- [ ] Remaining (in order): 7 TripRow/year groups/swipe-delete+undo; 8.5 Profile; 8.2 welcome split, results reveal, travel step; 8.4 Guides; 8.6 Splash; tab crossfade; grep gradients/glows; sweep; build+emulator check.
- [x] 7. TripCard row + TripGroups (year headers, visible Edit/Delete, swipe delete, Undo snackbar) in History/Planner/onboarding
- [x] 8.5 Profile (identity, grouped rows, edit sheets, text reset); 8.2 welcome split + progress 3px
- [x] 8.2 results reveal (navy hero + rising light sheet). Tests updated, 82 pass. Remaining: Splash, Guides, tab crossfade, gradient grep, build+emulator.
- [x] Splash tile, tab settle animation, Guides hub as grouped lists, gradient/glow sweep (only the wheel fade remains), 82 tests green.
- [ ] Not done from spec: dedicated Guides list redesign (search+chips+Start here), 8.7 other screens beyond system defaults, skeleton loading rows, trip form restyle, tests for new widgets (TripGroups swipe/undo).
- [x] Round 5 verified on emulator (welcome, date step, results, dashboard, profile, nav). Restored onboarding 'Add a trip' button after build (not yet re-verified on device).
- Bugfix round: onboarding travel step has explicit Add trip + empty state + Skip; name field hardened (footer collapses with keyboard, manual keyboard dismissal, autocorrect on for names). Tests added.
- Perf pass done: sizes -5.8..-6.8%, isolate content parse, RepaintBoundary, trip impact cache. Runtime metrics NOT measured (emulator unusable). See docs/PERFORMANCE.md
- Widget feature: Flutter sync + Android AppWidget done and unit-tested; iOS sources written but untested (needs Xcode target); no on-device widget verification (emulator would not boot).
- Nav: adaptive compact bar (nav_compact.dart, nav_bar.dart, shell.dart). Size: localeFilters en, widget logo 192px, lintVital disabled for release (AGP9 lint crash). Release arm64 APK 17.72MB -> 17.68MB (libs now stored uncompressed under AGP 9).
