# CitizenshipNZ: UI/UX Design Specification

Single source of truth for the redesign. Audience: Claude Code, implementing in the existing Flutter 3.24.4 / Dart 3.5.4 project.
Status: all decisions below were agreed with the product owner (Nadin) in a design review, screen by screen. Items marked **[Default]** were not discussed individually and follow the system rules; they are safe to implement and easy to revisit.

---

## 0. Ground rules for implementation

1. **Do not touch the calculation engine.** Everything is derived from the existing `eligibilityProvider`, `eligibilityProgress(result)`, `findEarliestDate`, profile and trip state. No new calculation logic anywhere. Where a design needs a number (progress, days, dates) it already exists.
2. Keep the architecture (Riverpod, GoRouter, `core/widgets` design system, `TileGrid`, `StackPage`/`TabPage`). Change the design system first; screens inherit.
3. Flutter 3.24 constraints: no `Color.withValues`, use `withOpacity`. Do not use overshoot curves on anything that animates a `BoxShadow`. Overshoot is allowed only on scale/translate.
4. Every tappable widget keeps `Semantics(container: true, button: true, label: ...)`. Touch targets >= 44x44.
5. Respect reduce-motion everywhere (`reduceMotion(context)` in `core/widgets/motion.dart`): durations become zero or a plain 150 ms fade.
6. Do not run `dart format lib` on the whole tree. `flutter analyze` must be clean; `flutter test` must pass (including the 320x640 @ 1.3x text-scale test in `test/onboarding_flow_test.dart`). Release APK build takes ~17 min: build once at the end, in the background.
7. Some small partial edits already exist from an exploratory pass (see section 12). They are consistent with this spec except where section 12 says to undo them.

---

## 1. Decision log

| Area | Decision |
|---|---|
| Visual direction | **A, refined navy hybrid.** Light pages, exactly one dark "moment" per screen (the countdown hero), floating navy bottom nav. |
| Buttons | Navy pill with a blue arrow chip on the right. Flat, no gradient, no glow. |
| Icons | Outline icons; filled variant only for the selected nav tab. A box behind an icon only for the two primary actions on the dashboard. Everywhere else: plain navy line icons. |
| Nav icon set | **B, journey themed** (see 7.3). |
| Animation personality | **Smooth reveal.** Staggered rise-in, soft easing, count-up numbers. One spring moment only: the "eligible now" celebration. |
| Screen transitions | **Slide and fade**, same on both platforms (iOS keeps native swipe-back, see 6.4). Tabs crossfade. |
| Countdown hero | **Ring + journey strip** (visa date, today, earliest date). Thin flat arc, no glow. |
| Dashboard | Light greeting, hero, quick actions directly under it, breakdown, estimate note shrunk to one line plus a link. |
| Date selector | **Split screen:** navy header with big live date, light panel with wheels. |
| Welcome | **Split:** navy header with the logo tile, light body with the three benefits. |
| Results | **Dark reveal + rising light sheet.** |
| Trips (History + Planner) | **Compact rows grouped by year**, each row with visible **Edit and Delete** buttons, plus swipe-to-delete as a shortcut. |
| Guides | "Start here" featured card, chips, thin list rows with read time, checklist row with progress. |
| Profile | Avatar + "Stored on this device", tap-to-edit rows, one grouped list for the rest, text-style Reset. |
| Launcher icon | Original logo, black on pure white, **eye restored**, current geometry (see section 10). |

---

## 2. Color palette

Keep the existing `AppColors` names and values. Only additions are marked NEW.

### Core
| Token | Hex | Use |
|---|---|---|
| `nav` | `#0B1B33` | The one dark color: hero card, bottom nav, navy buttons, dark headers, primary tiles |
| `navy` | `#051120` | Deepest navy (rare) |
| `brand` | `#3B5BF6` | Accent: selected nav capsule, arrow chip, links, selection, planned items |
| `brandHover` | `#2F4BE0` | Pressed brand |
| `brandSoft` | `#EEF1FE` | Wheel selection band, soft chips, "Planned" chip |
| `brandLine` | `#D6DDFB` | Hairline on brandSoft |
| `pageBg` | `#F4F6F9` | Page background |
| `surface` | `#FFFFFF` | Cards, grouped lists, inputs |
| `line` | `#DFE4EB` | 1 px borders and dividers |
| `text` | `#101828` | Headings, primary text |
| `body` | `#2B3648` | Body text |
| `muted` | `#5B6B7D` | Secondary text |
| `faint` | `#8A97A6` | Placeholders, tertiary |
| `onDarkMuted` | `#B8FFFFFF` | Secondary text on navy |
| `navInactive` NEW | `#9FB0CE` | Inactive nav icon/label (already hard-coded in `shell.dart`) |
| `darkTrack` NEW | `#1FFFFFFF` | Ring track, hairlines on navy |

### Status
| Token | Hex | Use |
|---|---|---|
| `success` / `successSoft` | `#15803D` / `#DCFCE7` | Met requirement |
| `warning` / `warningSoft` | `#B45309` / `#FEF3C7` | In progress |
| `danger` / `dangerSoft` | `#B91C1C` / `#FEE2E2` | Errors, Reset |
| `cream` / `creamLine` / `amber` | `#FDF4E3` / `#EFD9A8` / `#8A5D0B` | Independence notice only |

### Hero stage accents (solid arc color, no gradient)
| Stage | Condition (unchanged) | Arc / accent |
|---|---|---|
| early | progress < 0.4 | `#8FA2FF` |
| moderate | 0.4 to < 0.75 | `#7DD3FC` |
| approaching | >= 0.75 | `#4ADE80` |
| eligible | eligibleNow | `#4ADE80` |
| none | notFound | `#FBBF24` |

### Color rules
- Exactly **one dark block per screen** (the hero or a dark header) plus the nav bar. No second navy card on the same screen, except the two primary action tiles on the dashboard and the "Start here" card on Guides, which are the screen's single focal block.
- **No gradients and no glows anywhere.** Remove: gradient on `TabPage` header, hero background gradient and radial glow, ring glow (`MaskFilter.blur`), nav bar gradient, primary button gradient, primary tile gradient/shadow, date-stage drifting glow.
- Shadows only on elements that float above content: the bottom nav (one soft shadow). Cards are flat with a 1 px `line` border; stop using `AppShadows.sm` on cards.

---

## 3. Typography

Keep **Plus Jakarta Sans** (already bundled) and the existing `AppText` styles. Adjustments:

| Style | Size / weight | Notes |
|---|---|---|
| `hero` | 30 / 800, -0.5 | Only on navy |
| `h1` | 26 / 800, -0.3 | Page title / greeting |
| `h2` | 21 / 700 | Section titles |
| `h3` | 17 / 700 | |
| `title` | 15.5 / 700 | Row and tile titles |
| `body` | 15 / 400, 1.55 | |
| `bodyStrong` | 15 / 600 | |
| `small` | 13 / 400, muted | |
| `label` | 11.5 / 700, +0.8 tracking, UPPERCASE | Kickers, field labels, year headers |
| `button` | 16 / 700 | 14 for compact |
| Countdown number | ring diameter x 0.27 / 800, -2 tracking | White on navy, tabular figures |
| Big date (date screen) | day 56 / 800, month 22 / 700, year 18 / 600 @ 78% white | tabular figures for the day |

Rules: sentence case for titles and buttons; UPPERCASE only for `label`. Support text scale up to 1.3 without overflow (use `FittedBox(scaleDown)` for single-line figures, never fixed heights on text containers).

---

## 4. Spacing, radii, elevation

Keep `AppSpace` (4/8/12/16/20/24/32). Radii:

| Element | Radius |
|---|---|
| Cards, grouped lists, tiles | 18 (`AppRadii.lg`) |
| Hero card | 28 |
| Dark header bottom corners | 28 |
| Bottom sheets | 24 top |
| Floating nav bar | 28 |
| Buttons | pill (height / 2) |
| Chips | 99 |
| Inputs | 16 (`AppRadii.control`) |

Page horizontal padding 16 (20 inside dark headers). Max content width 640, centered (`maxContentWidth`).

---

## 5. Components

### 5.1 Buttons (`core/widgets/buttons.dart`)
- **Primary:** background `nav`, white label (700), pill, min height 56 (compact 44). Trailing 36 px circle in `brand` holding an arrow (`Icons.arrow_forward_rounded`, white, 18). Label left-aligned inside with 20 px padding; the chip sits 6 px from the right edge. Use `trailingIcon` as the chip content; if no `trailingIcon` is passed, no chip and the label is centered. Flat: no shadow, no gradient.
- **Secondary:** white, 1 px `line` border, `text` label, pill, no chip.
- **Soft:** `brandSoft` background, `brand` label.
- **Ghost / text:** transparent, `brand` label (navy for "Skip for now").
- **Danger:** text style in `danger` (no fill) for Reset; filled `dangerSoft` only inside confirm dialogs.
- **Light** (on navy): white, `nav` label.
- **Press:** scale to 0.97 in 120 ms (`easeOutCubic`), arrow chip translates +4 px; `HapticFeedback.lightImpact()` on primary/danger.
- **Loading:** spinner replaces the arrow chip (or label prefix if none); button stays enabled-looking, taps ignored.
- **Disabled:** 45% opacity, animated over 180 ms.

### 5.2 Cards and lists (`cards.dart`)
- `AppCard.normal`: white, 1 px `line`, radius 18, **no shadow**. `flat` is now identical to `normal`; keep the enum value to avoid churn.
- **Grouped list** (new widget `GroupedList`): one white container, radius 18, 1 px border, rows separated by hairlines inset 16, row min height 56, leading plain icon 22 px in `nav`, title `title`, optional trailing value (`small`) and chevron. Used by Profile, Guides, Settings, About, Legal, FAQ-style lists.
- `ListRow` (standalone) is kept for compatibility but restyled as a grouped-list row (no icon box).
- `AppBadge` / chips: unchanged shape; "Planned" = `brandSoft` bg + `brand` text.
- `Callout` and `IndependenceNotice` keep the cream treatment (legal text, see 8.1).

### 5.3 Icons
- Material Icons only (no new package). **Lines = `_outlined`; filled = `_rounded`.** Never mix `_rounded` into unselected states.
- Sizes: nav 22, row leading 22, tile 24, inline 18, chip 16.
- Color: navy (`nav`) on light, `brand` for planned/active, `navInactive` on the nav, white on navy.
- **Box rule:** an icon gets a 40 px rounded-12 box only on the two primary dashboard tiles (box = `brand`, icon white) and in `EmptyState` (64 px circle, `brandSoft`). Every other icon is plain.
- Icon map (verify each exists in 3.24; if not, use the fallback):

| Meaning | Outlined / filled | Fallback |
|---|---|---|
| Dashboard | `donut_large_outlined` / `donut_large_rounded` | `pie_chart_outline` / `pie_chart_rounded` |
| History | `flight_takeoff_outlined` / `flight_takeoff_rounded` | |
| Planner | `route_outlined` / `route_rounded` | `alt_route_rounded`, `map_outlined` |
| Guides | `explore_outlined` / `explore_rounded` | |
| Profile | `account_circle_outlined` / `account_circle_rounded` | |
| Add a trip | `add_location_alt_outlined` | |
| Plan a trip | `route_outlined` | |
| Residency | `home_work_outlined` | |
| Checklist | `checklist_rounded` | |
| Edit | `edit_outlined` | |
| Delete | `delete_outline_rounded` | |
| Privacy | `lock_outline_rounded` | |
| Search | `search_rounded` | |
| Chevron | `chevron_right_rounded` | |

### 5.4 Inputs
White fill, 1 px `line`, radius 16, label above in `label` style, focus border `brand` 1.5 px, error border `danger` with message in `danger` below (live region).

---

## 6. Motion specification

### 6.1 Tokens (`AppMotion` in `motion.dart`)
`fast` 140 ms, `base` 260 ms, `slow` 420 ms. Curves: `enter` = `Curves.easeOutCubic`, `emphasized` = `Cubic(0.2, 0, 0, 1)`.

### 6.2 Reveal (staggered entrance)
Fade + translateY 16 px, 420 ms `emphasized`, stagger 60 ms per index, max index 8, single `AnimationController` per widget (no timers). Apply to: hero, quick-action tiles, section blocks, list rows (first 8 only; later rows appear instantly). Reduce-motion: shown immediately.

### 6.3 Numbers and progress
- **CountUp:** 900 ms `easeOutCubic` from 0 (days left, counters). Static under reduce-motion.
- Ring arc: 900 ms `easeOutCubic`, in step with the count-up. Linear progress bars: 650 ms.
- **Eligible now:** the only spring. Ring fills, check icon scales 0.6 to 1 with `Curves.elasticOut` (600 ms, scale only), existing `Celebration` particles stay (reduced to 20), `HapticFeedback.mediumImpact()` once.

### 6.4 Navigation
- **Push/pop (Android and all non-iOS):** custom `PageTransitionsBuilder` "slide and fade": incoming page translates from +24 px on X to 0 with fade 0 to 1, 380 ms `emphasized`; outgoing page translates to -12 px and fades to 0.4. Register for `TargetPlatform.android` (and fuchsia/linux/windows) in `AppTheme.pageTransitionsTheme`.
- **iOS:** keep `CupertinoPageTransitionsBuilder` so native swipe-back works. The visual is near-identical (horizontal slide). This is a deliberate exception.
- `_fade` splash/onboarding route transition: 300 ms.
- **Tab switching:** content crossfades 220 ms with an 8 px upward settle. Implement via `StatefulShellRoute.indexedStack`'s `navigatorContainerBuilder` wrapping branches in `AnimatedOpacity`/`AnimatedSlide` (keep state of branches; do not rebuild).
- Reduce-motion: all of the above become a 150 ms fade.

### 6.5 Micro-interactions
- Press scale 0.97 on every tappable (existing `PressScale`, curve `easeOutCubic`, 120 ms).
- Haptics: `selectionClick` on nav change and on each wheel snap; `lightImpact` on primary buttons; `mediumImpact` on the eligible reveal; `heavyImpact` never.
- Delete: row collapses (height + fade, 220 ms) then a SnackBar "Trip deleted" with Undo (5 s).
- Loading: no full-screen spinners. Button-level spinner (5.1). Content comes from bundled assets, so lists render immediately; if a list takes >300 ms show 3 skeleton rows (flat `line` rectangles, 1.2 s opacity pulse 0.5 to 1). Splash: logo tile fades and scales 0.92 to 1 over 450 ms.

---

## 7. Navigation design

### 7.1 Bottom bar (`app/shell.dart`)
- Floating, flat `nav` (#0B1B33), height 70, radius 28, margins L14 T6 R14 B10 (plus safe area), 1 px `darkTrack` border, one soft shadow (`0x520B1B33`, blur 26, offset 0,10). No gradient.
- 5 tabs, **labels always visible** (11 px, `FittedBox(scaleDown)`).
- **Selected:** a `brand` capsule (54x32, radius 16, **no glow**) behind the icon, white filled icon, white 800 label. **The capsule is one shared widget that slides** between tabs (animate its horizontal offset in a `Stack`, 260 ms `emphasized`), instead of fading per tab. Icon swaps outlined to filled with a 0.7 to 1 scale + fade.
- **Unselected:** `navInactive` icon (outlined) and label (600).
- Semantics: `'$label, tab $n of 5'`, `selected`, `button`. Haptic `selectionClick` when index changes. Re-tap the current tab = go to branch root (existing behavior).
- Android back on a non-dashboard tab returns to the Dashboard first (existing behavior, keep).

### 7.2 Tab order and names
Dashboard, History, Planner, Guides, Profile (unchanged).

### 7.3 Icons
See the icon map in 5.3 (section "Nav" rows): donut ring echoes the countdown, plane = trips, route = planning, compass = guidance, account circle = you.

### 7.4 Page headers
- **Tab pages (`TabPage`)**: no dark band. Light header on `pageBg`: optional kicker (`label`, `muted`; the Dashboard uses today's date, e.g. "Thursday 26 November"), title `h1`, optional subtitle `small`. Status bar icons dark.
- **Pushed pages (`StackPage`)**: AppBar becomes light (transparent over `pageBg`, `text` title 17/700, navy back arrow, no elevation). Status bar icons dark.
- Screens with their own dark header (Welcome, Residency date step, Results) set status bar icons light.

---

## 8. Screens

### 8.1 Dashboard (`features/dashboard`)
Order, top to bottom:
1. **Greeting** (TabPage header): kicker = today's date, title `Hello, {firstName}` (or `Welcome back`), no subtitle.
2. **EligibilityHero** (the one dark block), flat `nav`, radius 28, padding 20/16:
   - Stage pill (existing text/icon, accent tint) centered at top.
   - Ring: diameter `min(220, width - 110)`, stroke 10, track `darkTrack`, **solid** arc in stage accent, rounded cap, **no glow and no sweep gradient**. Start-cap dot artifact is removed by drawing a plain stroked arc.
   - Center: `CountUp` days (white, 800) over `DAYS LEFT` label; eligible: check icon + `ELIGIBLE NOW`; none: help icon + `NO DATE FOUND`. Remove the "% there" pill from the center; the percentage lives in the journey strip.
   - Under the ring: label `EARLIEST POTENTIAL ELIGIBILITY` and the date in white `h1` 26.
   - **Journey strip:** 2 px line, filled `stage.accent` from the start dot to "today"; three nodes: start (residency date, filled accent), today (white dot at `progress` position, with a small label), earliest (hollow, `navInactive` outline). Labels below: `Resident` + `formatShort(residency date)`, `Today`, `Eligible` + `formatShort(earliest)`. Data sources: profile residency date, `result.earliestIso`, `eligibilityProgress(result)`. If progress is 0 or 1 clamp the today node to the ends.
   - Message line (`motivationalMessage`) below the strip: stage icon (16) + text in `onDarkMuted`, no inner box.
   - Entrance: Reveal; ring + CountUp start 150 ms after.
3. **Quick actions** (no section header needed; optional `SectionHeader('Quick actions')` stays small):
   - Row of 2 **navy tiles**: *Add a trip* (`add_location_alt_outlined`) and *Plan a trip* (`route_outlined`). Flat `nav`, radius 18, 40 px `brand` icon box with white icon, title white, caption `onDarkMuted`. No gradient/shadow.
   - Below: 2x2 **light tiles** via `TileGrid`: *Travel history*, *Residency*, *Checklist*, *Guides*. White, 1 px border, **plain navy line icon (no box)**, title + caption. **[Default]** *Profile* is removed from quick actions (it is already a tab) and *Guides* added; revert if the owner prefers.
4. **Eligibility breakdown** (`SectionHeader` + existing `EligibilityBreakdown`), restyled per section 5 (flat cards).
5. **Estimate note:** replace the large cream callout with a single line `small` text in `amber`: "Estimate only, based on the dates you entered. Not an official decision. Confirm with the DIA presence calculator before you apply." followed by a text button "Open DIA presence calculator" (`open_in_new_rounded`). The full legal sentence (does not guarantee approval) stays in the breakdown detail and in Results. Legal wording must not be removed from the app.
6. `IndependenceNotice(compact: true)` stays at the bottom.
- Empty state (no residency): `EmptyState` with button "Add residency date".

### 8.2 Onboarding (`features/onboarding`), 5 steps
- **Progress:** 5 segments, 3 px high, gap 4, filled up to current. On navy headers: filled `brand`, empty `darkTrack`. On light steps: filled `nav`, empty `line`. Semantics stays `'Step n of 5'`. The "Step n of 5" text is dropped visually (kept for semantics). Back arrow top-left (not on step 0).
- **Step 0, Welcome (split):** navy header (radius 28 bottom, height ~220): progress, **72 px white rounded-20 tile containing the original logo**, caption `NZ citizenship calculator`. Light body: title "Know exactly when you can apply" (`h1`), three benefit rows (icons `donut_large_outlined`, `flight_takeoff_outlined`, `lock_outline_rounded`; plain navy; titles kept: *A live countdown*, *Travel-aware*, *Private by design*). Primary button "Get started" with arrow chip pinned at the bottom.
- **Step 1, Residency date:** the date selector screen (section 9).
- **Step 2, Travel history (light):** title "Your travel history"; trip list uses the **same grouped-by-year rows with Edit/Delete** as History (8.3); "Add a trip" primary button; the "I have not travelled" control keeps its logic (disabled when trips exist, existing message). Continue = primary.
- **Step 3, Profile ("Make it yours", light):** two inputs (first name, email, both optional) in the inputs style (5.4), primary "Continue", ghost "Skip for now".
- **Step 4, Results (reveal):**
  - Background `nav` full screen, progress on top, small line `{name}, here is your estimate` (`onDarkMuted`).
  - Ring (diameter ~ 0.5 of width, stroke 10) with CountUp; under it `DAYS LEFT` and the earliest date (white 800, 24).
  - **Sequence:** t=0 ring + count (900 ms); t=500 ms light sheet (`pageBg`, radius 24 top) slides up from the bottom over 420 ms `emphasized`; sheet contents Reveal-staggered; button last.
  - Sheet contents: *Physical presence* row (icon check/schedule in success/warning color, text from existing logic: met today or `X of 1,350 days, n of 5 annual periods`), one-line estimate note (as 8.1 item 5, including "does not guarantee approval" in full here), primary button "Go to my dashboard" with arrow chip.
  - Eligible now: spring celebration (6.3). No-residency case keeps the existing empty state with a back hint.
- Keep the existing redirect/`onboarded` logic.

### 8.3 History and Planner (`features/travel`)
Shared **TripRow** widget (replaces `TripCard` in lists; edit/delete logic reused):
- Container: part of a year group. Row min height 64, white, 1 px border group (radius 18, rows separated by hairline).
- Leading icon 22: `flight_takeoff_outlined` for past trips, `route_outlined` (brand) for planned.
- Title: `12 Jan → 26 Jan` (`bodyStrong`, `formatShort`); subtitle `14 days outside NZ` (`small`). Planned rows add a "Planned" chip.
- **Trailing: two visible icon buttons, Edit (`edit_outlined`, `brand`) and Delete (`delete_outline_rounded`, `danger`), each 44x44 hit area, 20 px icon, with `Semantics` labels `Edit trip n` / `Delete trip n`.** Delete opens the existing "Delete trip?" confirm dialog. Edit routes as today.
- **Swipe-to-delete** (end to start, red background with trash icon) as a shortcut; it uses the same confirm dialog; after delete a SnackBar with Undo re-inserts the trip.
- Validation: if the trip has a worst-severity issue, show it under the row (icon + message, `danger` or `warning` color), as today.
- **Year header:** `label` style `2025 · 23 DAYS` (year + total days outside, from existing trip day math), `muted`, 16 px above each group.
- **History screen:** TabPage light header, title "Time outside NZ". Two metric tiles side by side (flat white): *Trips recorded* (number 26/800 `brand`-free, navy) and *Days outside NZ in your 5-year window* (existing value). Then primary "Add a trip", then the year groups (past + planned together, planned flagged), then the "Plan a trip" link row and the existing footnote text. Empty state: `EmptyState` (existing copy).
- **Planner screen:** same row widget, planned trips only, primary button "Plan a trip", existing impact info unchanged.
- Rows use Reveal for the first 8.

### 8.4 Guides (`features/guides`)
Guides becomes a TabPage (light header "Guides").
1. Search field (5.4 style, `search_rounded`).
2. **"Start here" card** (flat `nav`, radius 18): `label` `START HERE` in `#8FA2FF`, guide title white 700, read time in `onDarkMuted`. **[Default]** featured = the eligibility guide; define a constant `featuredGuideSlug` and fall back to the first guide if the slug is missing.
3. Category chips: inactive white + `line` border + `muted` label; active `nav` fill + white label; show counts. Horizontal scroll, existing logic.
4. **Grouped list** (white container): first row = *Document checklist* (`checklist_rounded`, subtitle `{done} of {total} done` from existing checklist state, chevron); then one row per guide: title (`title`), subtitle = read time (**[Default]** `max(1, words / 200)` min computed from the guide text, shown as `N min read`; if unavailable show the category), chevron. No per-guide cards.
5. Count line `N guides` above the list; empty state unchanged (search_off icon, "Clear search").
6. Guide detail screen: light AppBar; content typography per section 3; **[Default]** otherwise unchanged.

### 8.5 Profile (`features/profile`)
1. **Identity block** (light, no dark band): 56 px circle, `nav` fill, white initial in 800 (person icon if no name); name `h1`; under it a pill `Stored on this device` (`brandSoft` bg, `brand` text, `lock_outline_rounded` 14). Subtitle text "Everything here stays on this device. No account is needed." moves to Settings/Privacy copy or stays as `small` under the pill.
2. **Details group** (grouped list): *Residency* (`home_work_outlined`, value `14 Mar 2022`, trailing `edit_outlined` -> `/residency`), *First name* (`person_outline`, value or "Add", trailing edit), *Email* (`mail_outline_rounded`, value or "Add", trailing edit). Editing name/email opens a **bottom sheet** (radius 24) with one input and a primary "Save" button; same validation and save logic as the current form. The always-open form card and "Save details" button are removed.
3. **More** (`label` header, then grouped list): Document checklist, Settings, About, Contact, Helpful links, Privacy Policy, Terms and Conditions (existing titles, plain line icons, chevrons).
4. **Reset:** centered text button "Reset profile and start again" in `danger`, existing confirm dialog.
5. Reveal on the three blocks.

### 8.6 Splash (`features/home/screens/splash_screen.dart`) **[Default]**
Navy full screen, white rounded-24 tile (96 px) with the original logo centered, tile fades + scales 0.92 to 1 over 450 ms, caption `NZ citizenship calculator` in `onDarkMuted` fades in 150 ms later. Keep existing load/error logic.

### 8.7 Screens not designed individually **[Default]**
Practice test (setup, quiz, results, review), Citizenship test info, FAQ, Updates (+ detail), About, Contact, Links, Legal, Settings, Checklist, Trip form, Learn hub. Apply the system: light AppBar (7.4), flat cards (5.2), grouped lists for list screens, primary/secondary buttons (5.1), line icons (5.3), Reveal stagger (6.2), slide-and-fade navigation (6.4), the palette (2). Quiz answer states keep success/danger semantics; correct/incorrect feedback uses `successSoft`/`dangerSoft` fills with a 1 px matching border. If any of these needs its own review, do it after the rest ships.

---

## 9. Date selector (`immersive_date_stage.dart`, `wheel_date_picker.dart`)

Behavior is unchanged: inline wheels, unset state until first roll, `normalizeWheelDate` rules, `min`/`max`, auto-push of the return date, `compact` for the trip screen, `onPreview`/`onChanged` semantics. Only the look and motion change.

### 9.1 Full-screen stage (onboarding step 1 and the Residency edit screen)
- **Header (navy `nav`, radius 28 bottom):** progress bar (onboarding only), back arrow, title (`h1` white), description (`body`, `onDarkMuted`), then the **big live date** directly in the header: day `56/800`, month `22/700`, year `18/600 @ 78% white`, weekday `label` in `#8FA2FF` above. No inner card, no border box, no shadow. When no date is chosen yet, text at 55% opacity and weekday reads `NOT SET YET`. Day, month, year each roll on change (existing 220 ms fade + 35% upward slide).
- **Body (`pageBg`):** the wheel panel, `DAY / MONTH / YEAR` small labels above (hidden when `compact`/short screens, as today). Hint/error text below in `small` (error in `danger` with icon, live region).
- **Footer:** the action buttons (primary "Continue" with arrow chip; secondary "Back"/others as today).
- **Removed:** the dark full-screen background, the drifting hue-changing glow (`DateStageBackground`), the glowing border on the date card.

### 9.2 Wheels
- Three wheels (day, month, year), item height 44, visible rows 5 (3 when compact or screen height < 700).
- **Selection band:** `brandSoft` (#EEF1FE), height 44, radius 12, full width inside 8 px side insets, behind the wheel text.
- Item text: selected 20/700 `text`; neighbors 16/500 at 55% opacity; outer rows 14/500 at 25%. Slight scale-up of the selected item (1.0 to 1.08). Light perspective only (`diameterRatio` ~ 2.2, `perspective` 0.003); no heavy 3D curvature.
- Snap with `FixedExtentScrollPhysics`; `HapticFeedback.selectionClick()` on each item change; momentum unchanged.
- Month wheel shows short names (Jan...Dec); year wheel is bounded by `min`/`max`.
- Trip screen compact selector: same wheels inside a white card (radius 18, 1 px border), band `brandSoft`.

---

## 10. Branding

- The logo `assets/brand/kiwi-logo-2048.png` is **used exactly as provided: black bird on pure white, with its white eye. Never recolored, tinted, outlined, shadowed or redesigned.** It is an RGBA PNG where the **eye is an opaque white pixel region, not a transparent hole**.
- In-app: always on a **white rounded tile** (Welcome 72 px, Splash 96 px, About as needed). No logo directly on navy without the tile.
- **Launcher icon fix (important):** `tools/make_icons.js` currently reads only the PNG alpha channel and paints all covered pixels black, so **the eye is lost in every generated icon** (adaptive, legacy, iOS, favicons). Change the source mask to an "ink" value that respects color: `ink = alpha * (255 - luminance(rgb)) / 255` (black bird = 1, white eye = 0, transparent = 0), then use `ink` wherever `alpha` is used (smallest-enclosing-circle fit, foreground layers, legacy and iOS composites, favicon/web icons). For the monochrome layer the eye must be transparent (alpha 0) so the themed icon shows a hole.
- **Geometry stays as it is** (the "Balanced" option the owner approved): fit the bird by its smallest enclosing circle into radius 0.30 of the 108 dp canvas (about 70% of the visible 72 dp area). Do not enlarge: a larger bird crosses the 33 dp safe-zone radius on round masks.
- Background layer pure `#FFFFFF`. iOS icons opaque full-bleed white composite, no alpha.
- Re-generate: `docs/brand/*` (favicon.ico/svg/png, apple-touch-icon, icon-192/512), `docs/app_icon_preview.png`, Android `mipmap-*` layers, iOS `AppIcon.appiconset`. Also check `docs/brand/kiwi-logo.svg` and `favicon.svg`: if they were traced from the logo they must include the eye as a white circle on the bird; regenerate or hand-fix.
- Acceptance: zoom on the 512 preview; the white eye is visible at the head and the silhouette matches the original.

---

## 11. Responsive and accessibility

- Layout: portrait phone first. Min supported 320 x 640 at 1.3x text. Content centered, max width 640 on tablets. Never fixed-height tiles; use `TileGrid`/`IntrinsicHeight`; ring diameter `min(220, width - 110)`; compact wheels when height < 700.
- Contrast: all text >= 4.5:1; non-text (ring arc on navy, icons) >= 3:1. `faint` text only for non-essential hints. Verify `navInactive` on `nav` (>= 4.5:1: #9FB0CE on #0B1B33 passes).
- Semantics: hero reads `"{days} days left. {n} percent of the way to your earliest date."` (existing); trip rows read `"12 January to 26 January, 14 days outside New Zealand"` plus Edit/Delete actions; journey strip is `ExcludeSemantics` (its data is in the hero label).
- Motion: reduce-motion honored (section 6). No auto-playing loops except skeleton pulse (disabled under reduce-motion).
- Language: English UI, sentence case, no exclamation marks in system copy.

---

## 12. Starting state (earlier exploratory edits) and what to do with them

An earlier quick pass already changed these files. Review and conform them to this spec:

| File | Current partial change | Action |
|---|---|---|
| `lib/core/widgets/motion.dart` | `AppMotion` tokens, `Reveal` rebuilt on a single controller with interval delay, `CountUp` widget | **Keep.** Use `CountUp` in the hero and Results. |
| `lib/app/shell.dart` | Nav icons changed (dashboard/luggage/event_available), bounce on selection | **Replace** with the 7.1 spec (new icon set B, sliding capsule, no glow, flat navy). |
| `lib/core/widgets/cards.dart` | Added `IconBadge`; `ListRow` and `EmptyState` use it | **Keep `IconBadge` only for the dashboard primary tiles and `EmptyState`.** Remove it from `ListRow` (plain icons). |
| `lib/core/widgets/buttons.dart` | Primary button got a gradient, `AnimatedOpacity` on disabled | **Remove the gradient** (flat navy per 5.1); keep the animated disabled fade. |
| `lib/app/router.dart` | `_fade` duration 450 to 300 ms | **Keep.** |

These were not compiled or tested; run `flutter analyze` and `flutter test` first.

---

## 13. Implementation order (suggested)

1. **Tokens and primitives:** `app_colors.dart` (NEW tokens), `app_theme.dart` (flat AppBar, page transitions theme, remove card shadows usage), `motion.dart` (6.1 to 6.3).
2. **Components:** buttons (5.1), cards + `GroupedList` (5.2), `progress.dart` (flat ring, solid arc, no glow, no start-cap dot), `pages.dart` (`TabPage` light header, `StackPage` light AppBar).
3. **Navigation:** `shell.dart` (7.1), custom page transition + tab crossfade (6.4).
4. **Dashboard:** `eligibility_hero.dart` (journey strip), `dashboard_screen.dart` (8.1), `eligibility_breakdown.dart` flat restyle.
5. **Date selector:** `immersive_date_stage.dart` + `wheel_date_picker.dart` (section 9). Update `test/wheel_date_test.dart` only for visual-structure changes; the date rules must still pass untouched.
6. **Onboarding:** welcome, travel step, profile step, results reveal (8.2); update `test/onboarding_flow_test.dart` selectors if finders break, keep the 320x640 @ 1.3x stress test green.
7. **Trips:** `TripRow`, year grouping, History + Planner (8.3).
8. **Guides and Profile** (8.4, 8.5), **Splash** (8.6).
9. **Branding:** fix `tools/make_icons.js` and regenerate assets (section 10).
10. **Sweep:** apply system rules to the remaining screens (8.7), then `flutter analyze` (clean), `flutter test` (all green), one release build at the end.

## 14. Acceptance checklist

- [ ] No gradients or glows remain in app UI code (grep `LinearGradient`, `RadialGradient`, `SweepGradient`, `MaskFilter`, `boxShadow` and justify any left).
- [ ] One dark block per screen (plus nav).
- [ ] Icons follow the outline/filled and box rules; nav icons are set B.
- [ ] Every trip row shows Edit and Delete; swipe-to-delete with confirm and Undo.
- [ ] Hero has the journey strip; ring is solid-color; count-up works; eligible celebration works.
- [ ] Date screen is split; wheels light; haptics on snap; date rules unchanged.
- [ ] Results screen reveals in sequence; legal estimate text present.
- [ ] Launcher icon shows the logo's white eye; black on pure white; no recolor.
- [ ] Reduce-motion verified; 320x640 @ 1.3x text no overflow; `flutter analyze` clean; `flutter test` green.
