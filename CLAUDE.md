# CLAUDE.md

Standalone Flutter Web CSR dashboard for Clicksone. Read README.md for
features, Firebase details, the build and known limitations.

Extracted from `clickstool87/clickstool-mobile-app`, `main` at
`061233bb50202e07ffdd4043e45f77758848c8e6`.

## Commands

```
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --dart-define-from-file=csr_web.json        # LIVE data
flutter build web --release --base-href /team/ --dart-define-from-file=csr_web.json
```

In Git Bash, set `MSYS_NO_PATHCONV=1` for the build, or `/team/` becomes a
Windows path. On the development PC, Flutter is not on PATH; it is in
`%LOCALAPPDATA%\ClicksOneDev\flutter-sdk-3.50.3\bin`.

## Architecture

- `lib/main.dart` reads `CSR_FIREBASE_*` dart-defines. With them it uses
  `FirebaseCsrAuth` and `FirestoreCsrRepository`. Without them:
  `ConfigErrorApp`. There is no demo mode.
- `CsrApp` > `_Gate` (restores the session, completes email links) >
  `CsrLoginScreen` or `CsrShell`: one page with `ClientList`, `ChatThread`
  (chat_panel.dart) and `ClientDetails`, plus the bell and offer dialogs.
- Screens talk only to the `CsrAuth` and `CsrRepository` interfaces. A new
  data operation goes in the interface, the Firestore version and the test
  sample data (`test/support/demo_data.dart`).
- State is plain `StatefulWidget` and Firestore streams.
- Browser-only code sits behind conditional imports (`*_web.dart` with a
  `*_stub.dart`), because `flutter test` runs outside a browser.

## Rules

- Firestore is shared with the live mobile app. Do not rename collections,
  fields or stored values (such as `OrderStatus.value`) here alone.
- Security rules live in the mobile app's repository. A new kind of write must
  be allowed there first. Do not add or deploy rules from this project.
- Test with `test/support/demo_data.dart` or `fake_cloud_firestore`, never by
  writing to live data.
- Never add a demo mode back: the dashboard only runs on live data.
- Build links to the dashboard with `dashboardUrl()`, not `Uri.base.origin` or
  a `/` path: the dashboard is hosted in a subfolder.
- Use relative asset paths, for the same reason.
- `csr_web.json` holds public client settings only. No service-account keys,
  passwords or private keys in this project.

## Keeping up with the mobile app

These files are copies. When the mobile app changes its version, compare and
bring over what the dashboard needs:

| File | Difference from the source |
| --- | --- |
| `lib/features/orders/models/service_order.dart` | No `OrderRequest` or payments |
| `lib/features/messages/widgets/chat_attachment_widgets.dart` | Web branches only |
| `lib/features/messages/data/*`, `models/conversation.dart` | Same |
| `lib/app/theme.dart`, `lib/core/*`, `lib/shared/*` | Same |

The dashboard now lives only in this repository: it was removed from the
mobile app's repository on 24 Dec 2026 (commit `8890b1d`), and the old Vercel
copy no longer updates from GitHub.
