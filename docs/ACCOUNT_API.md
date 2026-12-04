# Accounts and sync: prepared, not connected

There is no server or database yet. The app runs in Guest Mode; account screens say that services are not available.
**Registration, sign-in, password reset and multi-device sync do not work and must not be described as working.**

## Code
* `lib/features/account/services/auth_repository.dart` — `AuthRepository` interface; `UnavailableAuthRepository` is in use.
* `auth_controller.dart` — authentication logic and state (guest / signed in).
* `sync.dart` — `SyncRepository` interface, `LocalSnapshot`, `GuestDataLinker` (not called by any screen yet).
* Base URL: `--dart-define=CNZ_API_BASE_URL=https://...` (`apiBaseUrl`). No client reads it yet.

## Proposed REST contract (to agree with the backend; nothing implements it)
HTTPS only. Errors: `{ "error": "<code>" }`.

| Action | Request | Success | Errors |
|---|---|---|---|
| Register | `POST /v1/auth/register` `{email,password,firstName}` | `201 {user:{id,email,firstName},accessToken,refreshToken}` | `409 email_in_use` |
| Sign in | `POST /v1/auth/login` `{email,password}` | `200` same body | `401 invalid_credentials` |
| Restore | `GET /v1/auth/session` (Bearer) ; `POST /v1/auth/refresh` `{refreshToken}` | `200 {user}` | `401` |
| Sign out | `POST /v1/auth/logout` | `204` | |
| Password reset | `POST /v1/auth/password-reset` `{email}` | `202` always (does not reveal whether the email exists) | `429` |
| Has data | `GET /v1/sync` | `200 {exists,revision}` | `401` |
| Upload | `PUT /v1/sync` with `Idempotency-Key`, `{records:{<storage key>:<json>}}` | `200 {revision}` | `409 conflict` |

`records` are the local `cnz.entries.v1`, `cnz.calculator.v1`, `cnz.profile.v1`, `cnz.checklist.v1`. Each entry's
`visaIso` is the resident visa grant date, which is also the residency start date.

## Remaining work when the server exists
1. HTTP implementation of `AuthRepository` and `SyncRepository`; swap the two providers.
2. Secure token storage (Android Keystore / iOS Keychain). Needs a package or native code; never SharedPreferences.
3. Run `GuestDataLinker` after sign-in, show progress, and design conflict resolution (merge entries or choose one).
4. Download and apply server data (not designed yet), ongoing sync, revisions, and deletions.
5. What Sign out and Reset profile do to local and server data; account deletion (required by the app stores).
6. Server side: password hashing, rate limits, email delivery, privacy policy update.
7. Test against the real server on two devices before claiming sync works.

## Entry flow
First launch with no saved choice and no existing app data opens `/welcome` (Continue as Guest, Sign In, Create Account).
The choice is kept in `cnz.account.entry.v1` (`guest`, or `account` after a real sign-in); it holds no credentials.
Anyone with existing profile, residency, entry or checklist data never sees it and is recorded as a guest. Sign In and
Create Account do not save a choice while unavailable. Profile shows both buttons side by side at the top in Guest Mode;
Forgot password is reached from Sign In. A signed-in state would show the email and Sign out.

## Reset
Both full resets (Profile "Reset profile and start again", Settings "Clear all local data") call `resetAll()`, which
removes the residency/entries, profile, checklist, quiz, profile photo, `cnz.account.entry.v1` and `cnz.sync.v1`, then
opens the welcome screen. `cnz.newsletter.v1` (whether this device already signed up or declined) is kept. The widget is
sent a "missing" snapshot. When real accounts exist, reset must also sign out and clear the stored token.
Conflict strategy for now: never overwrite existing cloud data; stop and report a conflict (`GuestDataLinker`).
