# Research summary: citizenshipnz.com (25 November 2026)

## Method

Pages were opened in a browser and fetched as HTML. Design tokens were read from the site's `:root` CSS variables. The practice-test bank was read from the site's public `questions.js`. Every guide, update, FAQ, checklist and legal page was parsed into structured content by `scripts/`.

## Pages found and how they map to the app

| Website | App |
| --- | --- |
| Home (calculator, rules, test banner, common questions, RV2021 banner, checklist promo) | Home tab and Calculator tab |
| Calculator (visa date, trips, "Find my earliest date") | Calculator tab, trip modal, results screen |
| `/citizenship-test/` guide | Test info screen (at-a-glance facts plus the full guide as expandable sections) |
| `/citizenship-test/practice/` and `/quiz/` (practice and test mode, topic mode) | Practice setup, quiz, results, review |
| `/guides/` (37 guides in 6 categories) | Guides list and the single guide detail template |
| `/faq` (19 questions, 5 categories) | FAQ screen |
| `/checklist` (7 sections, 21 online items, variants for post/in person) | Checklist tab |
| `/updates/` (11 summaries of Beehive and DIA announcements) | Updates list and detail |
| `/about`, `/helpful-links`, `/privacy`, `/terms` | About, Helpful links, Privacy Policy, Terms |
| Contact | There is no contact page. The only published contact is `info@citizenshipnz.com` (About page, privacy policy), so the Contact screen shows only that, the website and the newsletter link. |

Not reproduced: the "email me the PDF" and newsletter forms (server needed), the live "calculations run" counter, user testimonials, and the ten citizenship-test topic study pages (`/citizenship-test/<topic>/`), which open on the website.

## Calculator

The website states the rules in its calculator, FAQ and guides: 1,350 days in the 5 years before applying; at least 240 days in each of five 12-month blocks counted backwards from the application date; departure and return days count as days in NZ; only days since the resident visa count. The site does not expose a calculation API, so the engine was implemented independently from those published rules (see README, "Calculator rules and assumptions") and checked against the site's worked examples.

## Citizenship test: status of each fact

- Announced 6 May 2026; planned for late 2027; DIA will confirm the exact date in 2027. Not in force today and not retrospective.
- Confirmed by DIA/govt.nz per the site: 20 multiple-choice questions, in English, in person; pass mark 15/20 (75%); 3 attempts then up to 3 more after at least 30 working days; exemptions (under 16, 65 or over, some waivers and medical/capacity cases); seven topics including Te Tiriti o Waitangi.
- Not yet announced: exact start date, fee amount (a per-attempt fee was agreed by Cabinet), locations.

The app marks each fact "Confirmed" or "Not yet announced" and says the test is not an active requirement.

## Practice questions

The 162 questions come from the website's own bank. The site says they are unofficial, written from official sources, and each links to its source. The app shows that label. The site's test mode has a count-up timer (time taken), not a countdown, so the app does the same. There is no difficulty field in the data.

## Design findings

Brand `#3B5BF6`, header `#0B0B0C`, hero navy `#051120`, page `#F4F6F9`, surface white, line `#DFE4EB`, text `#101828`/`#2B3648`/`#5B6B7D`, cream `#FDF4E3` with `#EFD9A8` border, success `#15803D`, danger `#B91C1C`, 10px field radius, Plus Jakarta Sans 800 for headings, white cards over a dark hero band.

## Implementation checklist

- [x] Research and design tokens
- [x] Flutter 3.24 / Dart 3.5 (migrated from React Native), Riverpod, GoRouter, SharedPreferences
- [x] Calculation engine and tests
- [x] Home, Calculator, Results, Learn, Practice (both modes), Guides, FAQ, Checklist, Updates, About, Contact, Settings, Legal, Helpful links
- [x] Persistence (calculator inputs, checklist) and clear-with-confirmation
- [x] Typecheck, unit/component tests, web export, manual browser run
- [ ] On-device run (Android/iOS) of native date pickers and haptics
