# CitizenshipNZ

A native Flutter app (Android and iOS) that recreates the core experience of [citizenshipnz.com](https://citizenshipnz.com/): the citizenship eligibility calculator, citizenship test information and practice test, guides, FAQ, document checklist, updates, about/contact and legal pages.

Migrated from the earlier React Native/Expo version. The old project is backed up outside this folder at `D:\nz-citizen-mobile-rn-backup`. This folder is the Flutter project: open it and run it. It is not a WebView and not a responsive website.

> CitizenshipNZ is an independent information platform. It is not affiliated with the Department of Internal Affairs, Immigration New Zealand or the New Zealand Government. Results are planning guidance, not legal advice. Always confirm with the [official DIA presence calculator](https://dia.services.govt.nz/presence-calculator/).

## Run it

```bash
flutter pub get
flutter run                 # a connected device or emulator
flutter test                # 70 tests
flutter analyze
flutter build apk --release # Android
flutter build ios --release # iOS (needs macOS and Xcode)
```

Built with Flutter 3.24.4 / Dart 3.5.4. Android needs JDK 17+ (the project uses Android Gradle Plugin 8.3.2, Gradle 8.6 and Kotlin 1.9.22).

Use a **release or profile build when testing on an emulator**: a debug (JIT) build can sit on the Android launch screen for minutes on a slow x86 emulator.

## How the app works

**First run: onboarding (5 steps).** Welcome, residency date, travel history (add, edit, delete trips, or tick "I haven't travelled"), optional name and email (skippable, no account), then your eligibility estimate. Answers are saved as you go, so quitting part-way resumes where you left off. After finishing, the app opens on the **Dashboard** every time. Onboarding only returns if you reset your profile or clear app data.

**Dashboard.** A large ring shows the **days left** until your earliest potential eligibility date, with the percentage of the way there, the date, a status badge and a message that matches your progress. Below it: the eligibility breakdown (total presence days, required days, days outside NZ, days still needed, the five annual 240-day periods, each with a progress bar, green when met and amber when outstanding), and quick actions (add a trip, travel history, plan a trip, edit residency, update profile, document checklist). Every figure is computed from your saved dates by the calculation engine, never hard-coded, and recalculates when you add, edit or remove a trip, edit your residency date, or when the date changes (at midnight and whenever the app returns to the foreground).

| Tab | What it has |
| --- | --- |
| Dashboard | The countdown, breakdown, estimate disclaimer and quick actions above |
| History | Past trips with edit and delete, trips recorded and days outside NZ in your window |
| Planner | Future trips, with the effect of each on your date, and the combined effect. The trip form previews the impact before you save |
| Guides | The citizenship test guide, practice test (both modes), 37 guides, FAQ, updates, helpful links |
| Profile | Edit name and email, edit residency, document checklist, settings, about, contact, legal, and reset profile |

The progress percentage is the share of time from your residency start to your earliest date that has passed (100% once you are eligible). It is derived, not stored.

## Calculator rules and assumptions

Pure Dart in `lib/features/calculator/models/presence.dart` and `services/dates.dart` (no UI code), tested in `test/presence_test.dart` (30 tests, identical to the React Native suite).

- 1,350 days in New Zealand in the five years before applying, and at least 240 days in each of five 12-month blocks counted backwards from the application date.
- Only days on or after the resident visa date count; the visa date counts as a resident day.
- Departure and return days both count as days in NZ; only days strictly between are outside NZ.
- Days with no trip are assumed to be in NZ, including future days, so planned trips must be entered.
- The application day is not in the window. 29 February boundaries use 28 February in non-leap years.
- Overlapping or touching trips are merged. Trips that ended before the visa are flagged and ignored.
- The earliest date is found by testing every candidate day (up to 25 years ahead).
- Check against the website's published example: visa 15 June 2021, no travel gives 10 February 2026.

DIA has not published exactly how it treats boundary days, so a day either side can change a result. The results screen says so.

## Project layout

```
lib/
  main.dart                 start-up (opens SharedPreferences, runs the app)
  app/                      app.dart (lifecycle refresh), router.dart (GoRouter, onboarding redirect), shell.dart (bottom nav), theme/
  core/
    models/content.dart     typed content models
    services/               content_repository.dart (loads assets/data)
    providers.dart          Riverpod providers
    utils/                  links.dart (in-app vs external links), blocks_util.dart
    widgets/                design system: buttons, cards, progress, controls, accordion, pages, date field, dialogs, motion
  features/
    onboarding/ dashboard/ travel/ profile/        personalised tracker
    calculator/ (engine + trip form) citizenship_test/ practice_test/ guides/ faq/ checklist/ updates/ about/ home/ (splash, guides hub)
assets/data/                content JSON generated from citizenshipnz.com
assets/fonts/               Plus Jakarta Sans (5 weights)
tools/                      make_icons.js (launcher icons), content/ (content pipeline)
test/                       70 tests
docs/                       RESEARCH.md, BACKEND.md
```

## Dependencies

| Package | Why |
| --- | --- |
| `flutter_riverpod` | Lightweight state: calculator, checklist and quiz notifiers; content provider |
| `go_router` | Declarative routes, bottom-tab shell, deep paths |
| `shared_preferences` | Persisting calculator inputs and checklist progress |
| `url_launcher` | Opening official links, email and the browser |
| `share_plus` | Sharing the checklist as text |

No networking, WebView, animation or icon packages: animations use Flutter's built-in implicit/explicit APIs and Material icons. The release APK is about 8.6 MB (x64).

## Design

Colours and type come from the website's CSS variables: brand blue `#3B5BF6`, near-black header `#0B0B0C`, navy `#051120`, page `#F4F6F9`, cream notice cards, Plus Jakarta Sans. Tab screens open with the website's dark hero band; content sits on cards below it. Tokens live in `lib/app/theme/`.

Animations are lightweight: staggered section reveals, press-scale feedback, animated progress bars and rings, animated checkbox, animated accordion height, question transitions, correct/wrong answer feedback (including a shake), count-up score, and a one-shot confetti on pass or eligibility. They are skipped when the OS "reduce motion" setting is on. Text scaling is respected but capped at 1.35x.

## Known limits

See [`docs/RESEARCH.md`](docs/RESEARCH.md) and [`docs/BACKEND.md`](docs/BACKEND.md). In short:

- Content is bundled from the website as a snapshot (25 November 2026), not live. `tools/content/` regenerates it.
- The website's email-the-PDF checklist, newsletter signup, live calculation counter and testimonials are not reproduced (they need a server or are user-generated).
- Practice questions are the website's own unofficial questions, labelled as such. The real test has not started.
- **Tested on:** `flutter analyze` (clean), 70 automated tests, and the earlier release build on an Android 15 emulator (Pixel 7): splash, home, calculator with the native date picker, results, trip screen, a full 20-question practice quiz with feedback and results, the leave-test confirmation on Android back, and checklist screens.
- **Not tested:** iOS (no Mac or iOS simulator was available; the iOS project and Cupertino date picker are built but never run), a physical device, and Android versions other than 15. Haptics cannot be felt on an emulator.
- The iOS bundle id is `nz.citizenship.citizenshipnz`; set a signing team in Xcode before building for a device.
