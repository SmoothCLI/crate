# Crate for iOS and Android

A native mobile app for [Crate](https://github.com/SmoothCLI/crate), built from one SwiftUI codebase with [Skip](https://skip.dev). It talks to a self-hosted Crate server through its `/api` and works as the owner.

## What it does

- **First-time setup** – enter your server address. If the server has no owner yet, the app can complete the server's `/setup` (instance name, owner username and password) right from the phone.
- **Sign in three ways** – owner username + password (with the 6-digit authenticator code when two-factor is on), or the app API key from `/admin → System → App API`. Both grant owner access, the same as the web app.
- **Stay signed in** – the server address, login method and credentials are saved on the device (Keychain on iOS, encrypted shared preferences on Android through SkipKeychain). A remembered session lasts across launches and server restarts, so there is no re-login on every open. Signing out or forgetting the server clears the stored credential.
- **Preview mode** – without a valid login the app stays read-only and shows sample queue and library content, with every mutating action explaining that you need to sign in. Nothing is sent to the server in preview mode.
- **Queue** – paste a track or playlist link, inspect it, review and edit tags/format/quality, pick tracks, see conflicts and choose skip or overwrite, then queue the download. Live progress comes from polling `/api/jobs`; active jobs can be cancelled, failed ones retried, and finished ones cleared or removed.
- **Library** – browse artists, albums and tracks, search and sort, and inspect track metadata and cover art.
- **Settings** – server details, signed-in method, account status, download defaults and sign-out / forget-server actions.

## Building and running

Requirements: Xcode, Skip CLI (`skip doctor`), and Android Studio / an Android emulator for the Android side.

```sh
cd mobile
skip verify
skip app launch            # builds iOS and Android and launches both
skip app launch --ios      # iOS simulator only
```

The Xcode workspace is `Project.xcworkspace`; the Android Gradle project is generated under `Android/`. `SKIP_ACTION=build` in `Darwin/CrateMobile.xcconfig` (or on the xcodebuild command line) compiles both platforms without installing to a device.

The iOS app permits plain HTTP servers for local/LAN instances (`NSAllowsArbitraryLoads`), and the Android manifest enables cleartext traffic for the same reason. Use HTTPS for anything reachable from the public internet.

## API compatibility

The app uses the same endpoints as the Crate web UI: `/api/me`, `/api/setup`, `/api/login`, `/api/login/2fa`, `/api/settings`, `/api/inspect`, `/api/plan`, `/api/jobs` (including cancel, retry, remove), `/api/library/browse` and `/api/library/track`. Credentials travel as `Authorization: Bearer <key>` for API-key sessions or as the `audiodl_session` cookie for password sessions.
