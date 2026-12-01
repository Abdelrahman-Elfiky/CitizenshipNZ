# Website parity report

Source of truth for logic and content: the website clone (`citizenshipnz-master.zip`, `index.html` engine, `questions.js`, `save_lead.php`).
Source of truth for UI: this app. No screen, layout, colour, icon, animation or navigation was changed.

## Discrepancies found and fixed

| Area | Website | App before | Now |
|---|---|---|---|
| 29 Feb boundary | 29 Feb minus N years = 1 March in non-leap years | 28 February | 1 March (`addYears`) |
| "Today" | Today's date in Pacific/Auckland, whatever the visitor's zone | Device-local date | NZ date incl. daylight saving (`nzWallClock`, `todayIso`); midnight roll-over uses NZ midnight |
| Quiz bank | 162 questions | 5 questions reworded/changed, 1 source missing (`passportConsent`) | All 162 identical (text, options, answer, explanation, source) |
| Guides / updates / FAQ / About / Test / Legal | Current pages | Snapshot missing guide `pr-to-citizenship` and update `test-provider-selected`; ~35 guides and several pages stale | Regenerated from the clone (`CNZ_SITE_DIR=<clone> node tools/content/crawl-content.js && node tools/content/build-content.js`) |

Already matching (verified by the parity test): 1,350-day total, 240 days in each of five 12-month blocks, departure/return days counted in NZ, blocks end the day before the application date, residence-start clipping, earliest-date search, "eligible now", trips before/straddling the visa date, visa-date limits (1990, not future), progress percent (floor of days elapsed / days to date).

## Verification

* `tools/parity/gen_website_parity.js` extracts the website's engine verbatim, pins "today", and writes 360 cases (`test/fixtures/website_parity.json`): never travelled, many trips, long absences, eligible now, approaching, future trips, trips before the visa, visa on 29 Feb, six reference dates including 29 Feb 2024.
* `test/website_parity_test.dart` runs the app engine on them: earliest date, eligible-now, total days today and on the date, and all five block counts today and on the date. **360/360 match.** Plus New Zealand date and daylight saving switch tests.
* `flutter test`: all 116 pass. `flutter analyze`: no errors or warnings (68 pre-existing infos, none in changed files).
* Not done: running on a device or emulator, release build, visual regression screenshots. UI code was not touched, so only the logic above can have changed what is displayed.

## Newsletter

The website sends every sign-up to `POST /save_lead.php` (`email`, `newsletter`, `source=citizenshipnz`, `placement`, `lists`, `extra`); the server handles duplicates (one row per email, flags only turn on), bounced/complained suppression, confirmation emails and forwarding to Across The Ditch. Credentials stay on the server.

* Added `lib/core/services/lead_service.dart`: the same contract, email validation, list allow-list, honest failure handling (only a server `success:true` is success). Covered by `test/lead_service_test.dart` with a mocked transport (no production subscribers created).
* **Sign-up control added (approved):** Contact screen, new row "Get email updates" opens a bottom sheet (`lib/features/about/widgets/newsletter_sheet.dart`) using existing components. Email field plus three unticked boxes (Citizenship updates, Document checklist, Across The Ditch); sign-up needs a valid email and at least one box. Success is shown only when the server confirms; refusals and network errors show the message and keep the sheet open. Covered by `test/newsletter_sheet_test.dart` (mocked transport). The existing newsletter link row is unchanged.
* The optional email in onboarding/profile stays on the device and never subscribes anyone. The settings text about the newsletter was updated to match.
* Not tested against the live endpoint, to avoid creating real subscribers.

## Differences left for a decision

1. **Overlapping trips.** The website subtracts overlapping days twice (it has no merging; the form only checks return >= departure). The app merges them, which is correct. Matching the website exactly would reproduce an overcount, so I did not; the parity cases contain no overlaps. Fix the website or tell me to replicate it.
2. **Features on the website without an app screen** (need new UI, not added): "travel budget" (how many more days away before the date moves), Save-as-PDF report, calendar reminder (.ics), reminder emails with `reminder`/`eligible_email` lists (`save_lead.php`), reviews (`save_review.php`), calculator usage logging (`log_data.php`), review/search. The app keeps its own extras (trip planner impact preview, widget, saved progress).
3. **Live content.** The website has no content API (HTML pages and `search-index.json` only), so content is still a bundled snapshot. Safest options: (a) re-run the generator before each release (now works from a clone), or (b) publish a build-time `content.json` from the website and let the app fetch it with the bundled copy as offline fallback. (b) needs a website-side change.
4. The website's `localStorage` result restore and gtag analytics have no equivalent and are not needed.

## Files

Modified: `lib/features/calculator/services/dates.dart`, `lib/features/calculator/models/presence.dart` (doc line), `lib/features/dashboard/services/eligibility.dart`, `test/presence_test.dart`, `tools/content/crawl-content.js`, `assets/data/{about,citizenshipTest,faq,guides,legal,questions,updates}.json`.
Added: `lib/core/services/lead_service.dart`, `test/lead_service_test.dart`, `test/website_parity_test.dart`, `test/fixtures/website_parity.json`, `tools/parity/gen_website_parity.js`, this file.
Untouched: `android/`, `ios/`, `pubspec.yaml`, `pubspec.lock`, all widgets/screens. Saved user data keys and formats are unchanged.

## Keeping both in sync

Re-run `gen_website_parity.js` + `flutter test test/website_parity_test.dart` whenever the website's calculator changes, and the content generator before every app release.

---

# Round 2: five-year timeline and newsletter popup

## Five-year presence timeline

**Website source:** `index.html` — `presenceOn`, `blocksOnDate`, `calculateCurrentProgress`, `renderTimeline`, `explainText`.
**App:** `PresenceTimelineCard` (`lib/features/dashboard/widgets/presence_timeline.dart`), engine `presenceTimeline` / `timelineReason` in `lib/features/calculator/models/presence.dart`. It replaces the old "Annual presence" card on the dashboard (the "Physical presence" card above it is unchanged).

Differences found and removed:

| Item | Website | App before | App now |
|---|---|---|---|
| Which date the blocks are counted back from | Default "On your date" (the earliest date), with a "Today" switch; today only when already eligible | Today only (a note gave only the total on the date) | Same two views and default |
| Block order | Oldest first | Newest first | Oldest first |
| Days "so far" vs "still to come" | Solid / light bar from days already behind you (`pastDays`) | Not shown | Same split, `pastDays` computed as the website does |
| Status per block | Not resident yet / N short / On track / Met | Met or short only | Same four |
| "Still needed" | Counted from today (an on-track block shows the days still to come) | Shortfall only | Same formula |
| Blocks before the visa | Shown, 0 days, "n/a" needed | Shown with a different caption | Same |
| Total | "N days in NZ [by your date] (1,350 needed)" | Separate card | Same line in the card |
| Explanation | `explainText`: eligible / 4 years 8 months point / reach 1,350 total / blocks short | Different wording | Same four messages (the "Why 4 years and 8 months?" link is omitted) |
| Bars | 365-day scale with a 240 mark | 240 scale | 365 scale with the 240 mark |
| 29 February, NZ "today" | 1 March rule, Auckland date | Fixed in round 1 | Used here too |

**Verified:** `tools/parity/gen_website_parity.js` now also records, per case, the website's blocks on the date (start, end, days, past days, not-resident flag), the blocks today, and the website's explanation. `test/website_parity_test.dart` checks all 480 cases (every field, all four explanations occur). Also edge-case unit tests: trip crossing a block boundary, several trips in a block, overlapping trips, visa part-way through a block, leap day, future days, status maths. Widget tests in `test/presence_timeline_widget_test.dart`.

**Remaining differences / ambiguities (not silently resolved):**
1. Overlapping trips: the website subtracts overlapping days twice; the app counts them once (see round 1). The website's behaviour looks like a bug, so the fixtures contain no overlaps.
2. The app's earliest-date search never returns a date before today and uses `visa+1` as the first candidate; the website starts at today. They agree on every generated case.
3. The website draws the month/day range once ("Each block runs from X to Y") only when all blocks share it; the app does the same.

## Newsletter popup

**What the website does** (`lead-capture.js`, `index.html`): signup popups are never tied to account registration. After a calculator result, a "second chance" popup opens once per session, 1.5–8 s after the result appeared (and only after the person scrolls to the PDF/Share row), never to someone already subscribed, always dismissable ("No thanks", ×, Escape, tap outside). It posts to `save_lead.php` with the lists the person agreed to; the Across The Ditch box is an optional, unticked checkbox.

**App behaviour:**
* Trigger: 8 seconds after the dashboard shows the eligibility result, only if that screen is in front (not another tab or sheet). One automatic prompt per app session.
* Not shown if the device has already subscribed, or the person already said "No thanks"/closed it. The website only limits it per session; the app remembers the decline permanently, as you asked. The Contact screen's "Get email updates" row always opens it (like the website's explicit buttons).
* Fields: email (validated), and three **unticked** choices: Citizenship updates, Document checklist, Across The Ditch newsletter. At least one is required. Nothing is ever subscribed automatically; the optional email saved in the profile only pre-fills the field.
* Sending: `submitLead` (`lead_service.dart`) to `save_lead.php` with placement `mobile_calculator_result` (popup) or `mobile_contact` (Contact row). "You're in." appears only after the server returns `success:true`; server refusals show the server's message, network and other transport errors are reported, and the sheet stays open.
* Persistence: `cnz.newsletter.v1` in SharedPreferences (`subscribed`, `dismissed`). New key; no existing data touched. Reset profile does not clear it.
* Authentication: the app has no accounts, so there is no "logged in" state. The saved profile email is the only identity, and is editable before sending.

**Differences from the website's popup (decisions for you):**
1. The website's calculator popup offers the *reminder* emails (3 months / 1 month / 1 week / on the day, `reminder`, `eligible_email` lists with `earliest_date`, trips). Your brief asked for exactly three choices, so reminders are not offered; adding them would need the earliest date and trip dates to be sent to the server.
2. The website's popup is shown only after scrolling to the result actions; the app uses a timer on the dashboard.
3. Persisting a decline is stricter than the website.

**Tests:** `test/newsletter_sheet_test.dart` (mocked transport only; no real subscriptions): nothing preticked, consent required, invalid email, unauthenticated vs prefilled profile email, success persisted, server refusal, network error, No thanks (explicit open does not remember it), timing of the automatic prompt, decline remembered across sessions, subscriber never prompted, keyboard open on a narrow screen. `test/lead_service_test.dart` covers the request contract and error handling.

## Results
`flutter analyze`: no errors or warnings (infos are the existing material-library deprecations). `flutter test`: 139 tests pass, including the website parity suite. Not run on a device in this round.

---

# Round 3: setup newsletter step, dashboard invitation rules, multiple eligibility entries

## Finding: the website has no multiple entries

I searched the whole website clone (`index.html` calculator, `lead-capture.js`, the PHP endpoints). The calculator has **one** residency date and one set of trips. It saves a single result in the browser (`localStorage` key `cnz_calc_v1`) and offers "Show my result" / "Start again", which clears it. There is no second entry, entry list, selector or per-entry timeline. So there was no website behaviour to copy; the multiple-entry feature below is an app-side feature that reuses the website's calculation engine unchanged for every entry. It does not change any website rule.

## Setup (onboarding)
New optional step after the profile step and before the result reveal (6 steps now): "Stay in the loop". Email field (prefilled from the profile email, editable), three unticked choices (Citizenship updates, Document checklist, Across The Ditch), **Subscribe** and **Skip for now**. Needs a valid email and at least one choice; success shows only after the server returns `success:true`; a refusal or network error shows its message and the step stays usable; Skip never blocks. Same form controller and `submitLead` / `save_lead.php` as the dashboard invitation and the Contact sheet (placement `mobile_onboarding`).

## Dashboard invitation: persistent rule
* Shown 8 s after the result is on screen, only when the dashboard is in front, once per session.
* Never to a subscriber (subscribed in setup, the invitation or Contact).
* After a decline (No thanks, closing it, or Skip in setup) it waits **14 days**; after the **second** decline it never returns on its own. The Contact row always opens it. State in `cnz.newsletter.v1` (`subscribed`, `declines`, `lastDeclinedMs`); the first version's `dismissed` flag is migrated as one decline.
* The website only limits it per session; this rule is the app's.

## Multiple eligibility entries
* Model: `EligibilityEntry {id, visaIso, trips}`. Each entry has its own residency date, its own trips and its own result from the same engine; entries never affect each other (test-proven).
* New entry: Profile > "Add another entry" opens the existing residency wheel screen in "new" mode. It starts with **no trips**, is selected, and the existing entries are untouched. A second entry for the same date is refused.
* Selected entry drives the whole app: `calculatorProvider.visaIso/trips` and `eligibilityProvider` now return the selected entry's data, so the dashboard, five-year timeline, travel history, planner, widget and the "Residency" row follow the selection without any screen changes.
* Profile "Eligibility entries": a card per entry (residency start date, status such as Eligible now / Earliest date, progress bar, days in NZ out of 1,350 and trip count), the active one outlined with an Active badge. Tap another to select it (animated); the active card offers View details (dashboard), Edit date, and Delete (with confirmation and Undo). The last remaining entry cannot be deleted; use Reset profile.
* Storage / migration: `cnz.entries.v1` = `{v:1, selectedId, entries:[...]}`. If it is absent, the original `cnz.calculator.v1` (date + trips) becomes exactly one selected entry on first launch. The original key is never deleted and is rewritten with the selected entry on every change, so older data and an older app version keep working. An unreadable entries record falls back to the original key. Reset profile clears both.
* Not website-derived, so please check: independent trips per entry (a new entry starts empty), entry identified by its date (no names), duplicate dates refused, last entry not deletable. `profile.noTravel` (the onboarding "no travel" flag) stays profile-wide.

## Tests added
`test/onboarding_newsletter_test.dart` (setup step: unticked, validation, success, server refusal, skip), `test/eligibility_entries_test.dart` (migration, restart persistence, create/select/edit/delete/undo, independent results vs the engine, dashboard follows selection, profile list/switch/delete, small phone), `test/newsletter_sheet_test.dart` extended (14-day cooldown, second decline, legacy data), earlier parity and timeline suites unchanged. Mocked transport everywhere; no real subscriptions.

## Results
`flutter analyze`: no errors or warnings (infos are the existing material-library deprecations). `flutter test`: all tests pass (159) including website parity. Not run on a device in this round (no install, as requested).

## Remaining differences / limits
* No website equivalent of multiple entries (above).
* The new-entry date screen is covered by state tests only (the wheel interaction is not widget-tested).
* Widget (home screen) shows the selected entry.

---

# Round 4: DD / MM / YYYY dates and the two newsletter options

## Date entry
**Website:** the calculator's date fields are three segments in the order DD / MM / YYYY (`buildField`: placeholders DD, MM, YYYY), with messages such as "Enter a real date, for example 15/03/2022.", visa not in the future, not before 1990, trips not before the departure.
**App:** the shared wheel selector (`WheelDateSelector`, used for the residency date in setup and Profile, and for trip dates) was already day, month, year, but showed month names and no format. Now:
* A header "DD / MM / YYYY" (with Day / Month / Year under each code) is aligned over the three wheels, and a "/" sits between them.
* The month wheel shows two-digit numbers (01-12) instead of names; the day wheel was already two digits.
* The large readout shows `15 / 06 / 2021` with the weekday and long date above it for clarity.
* The setup description says "entered as DD / MM / YYYY".
* Validation is unchanged because it cannot be bypassed: the wheels only produce real dates (29 February is allowed in leap years and snaps to 28 February when the year moves to a non-leap year; day is clamped to the month length), the same 1990 / not-in-the-future limits as the website apply, and the stored value is still the ISO `YYYY-MM-DD` string, so no calculation or saved data changes.
* Applies to trip dates too (same component), for consistency with the website.

## Newsletter: two options
Replaces the three choices everywhere (setup step, dashboard invitation, Contact sheet — one shared widget, `NewsletterFields`):

| Option | Wording (exactly) | Rule | Sent to `save_lead.php` |
|---|---|---|---|
| 1 | The application checklist (PDF) and DIA rule updates | Required, tagged "Required to subscribe", highlighted, unticked by default | `lists: ["checklist","rule_alerts"]` |
| 2 | Yes, send me Across The Ditch: the money moves new Kiwis wish they knew sooner | Optional, tagged "Optional", unticked by default | adds `"across_the_ditch"` and `newsletter=across_the_ditch` |

**Backend verification** (`save_lead.php`, `lead-capture.js`, `index.html offer()`): option 1 is exactly the website's calculator offer for someone who can apply now (`lists:['checklist','rule_alerts']`, label "The application checklist (PDF) and DIA rule updates"); on the server `checklist` sets `wants_checklist` and sends CNZ-TX-02, `rule_alerts` sets `wants_updates` and (no reminder in the submission) sends CNZ-TX-03. `across_the_ditch` is forwarded to Across The Ditch's own signup and is never stored in the CitizenshipNZ list. `newsletter` must equal `across_the_ditch` exactly when that list is present, and `source` must be `citizenshipnz`; both are already enforced by `submitLead`. No new fields or endpoints. The Across The Ditch wording is the website's `optInHtml` text (the website makes "Across The Ditch" a link, the app shows plain text).

Rules enforced in the app: nothing is ever auto-ticked; option 2 alone cannot subscribe (the required option is flagged with an error and nothing is sent); a valid email is required; success is shown only when the server returns `success:true`; server refusals and network errors keep the form open with the message.

Differences from the website: the website's calculator offer also includes reminder emails and sends the earliest date and trips; the app does not (as decided earlier). The website sends `extra.eligible_now`; the app does too (it selects the checklist email variant).

## Tests
`test/wheel_date_test.dart` (DD / MM / YYYY order and labels, numeric months, 29 Feb leap handling, ISO output; the existing logic tests cover invalid days and range limits), `test/newsletter_sheet_test.dart` (exact wording and tags, only-ATD refused, required-only, both, untick, controller-to-lists mapping), `test/onboarding_newsletter_test.dart` (same two options in setup, ATD alone refused, required-only sends the website lists). The dashboard invitation and Contact sheet use the same widget and are covered in the same file. All with mocked transport.

## Results
`flutter analyze`: no errors or warnings (infos are the existing material-library deprecations). `flutter test`: 168 pass, including the website parity suites. Not installed or built for a device, as requested.

---

# Round 5: default residency date on the first setup page

* The residency page of setup now opens on **01 / 01 / 2022** as a real value: when the person enters that page and no residency date exists, `defaultResidencyIso` (`2022-01-01`) is saved through the normal path (`setVisa`), so the eligibility calculator, the entry record and local storage all hold it immediately. Continue works without touching the wheels and there is no empty-date error. Rolling any wheel replaces it. An existing saved date is never replaced (the default is only applied when the date is empty), and nothing in the calculation changed.
* The navy header of that page showed the month as a word; it now shows `01 / 01 / 2022` with a "DD / MM / YYYY" caption, so the first page is DD / MM / YYYY end to end (the website's own field order). The weekday and long date stay above it for clarity.
* The website has no default (its field starts empty); this default is an app choice requested by the product owner.
* Tests: `test/default_residency_test.dart` (initial value shown and saved, Continue untouched, replace by selection, restart persistence, existing date kept, validity of the default); `test/onboarding_flow_test.dart` updated (no empty-date error any more).

---

# Round 6: first option pre-selected and locked

* Option 1 ("The application checklist (PDF) and DIA rule updates") is ticked when any newsletter form opens and cannot be unticked (tapping it does nothing); it looks selected, not disabled, tagged "Always included". Every subscription therefore sends `lists: ["checklist","rule_alerts"]`.
* Option 2 (Across The Ditch) starts unticked and toggles freely; when ticked, `across_the_ditch` and `newsletter=across_the_ditch` are added. It cannot subscribe on its own because option 1 is always present.
* "Skip for now" is the only way past the form without subscribing, in all three places (setup step, dashboard invitation, Contact sheet; the invitation used to say "No thanks"). Skipping sends no request and never marks the device as subscribed; in setup and the dashboard invitation it records a decline (14-day rule from round 3).
* The email is still validated, and success is shown only after the server confirms.
* This matches the website's own calculator offer (checklist + rule_alerts always, Across The Ditch as an unticked opt-in checkbox).
* Tests: `test/newsletter_sheet_test.dart`, `test/onboarding_newsletter_test.dart` (initial state, cannot untick, toggle second, first always sent, skip sends nothing and does not subscribe, cooldown rules unchanged).
