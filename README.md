# Clicksone CSR Dashboard

The web app the Clicksone support team uses to answer client chats and move
orders along. It is a standalone Flutter Web project that works on the **same
Firebase project and Firestore data as the Clicksone mobile app**, so whatever
a CSR does here shows in the client's app straight away.

| | |
| --- | --- |
| Extracted from | https://github.com/clickstool87/clickstool-mobile-app (branch `main`) |
| Source commit | `061233bb50202e07ffdd4043e45f77758848c8e6` (23 Dec 2026) |
| Flutter used | 3.50.3 (Dart 3.14.3); the lock file needs Flutter 3.47 or newer |
| Planned address | https://clicksone.com/team/ |

## What it does

- **Sign-in**: the one Clicksone Gmail account, with Google or an emailed
  sign-in link. The browser stays signed in. Any other account is signed
  straight out.
- **One page**: clients on the left (latest message first, unread counts,
  search), the open chat in the middle and the client's details on the
  right (orders with us and their status, about: name, email, on Clicksone
  since, from; active services). On a phone the three show one at a time.
- **Chat**: replies as "ClicksOne Team"; photos and files (up to 5 MB each,
  10 per message); emoji; quick replies (suggestions until the team saves its
  own, in `teamQuickReplies`); emoji reactions; typing indicators; unread
  counts and mark-as-read; a switcher when a client has several chats.
- **Create an offer**: pick one of the services (from `services`), describe
  the offer, set revisions, delivery, price (US dollars, up to 20,000), an
  optional end date and what it includes. It is saved in `offers` and shows in
  the chat as a card; the team can withdraw it while the client has not
  answered.
- **Bell**: unread client messages and offers a client accepted or declined.
- **Client notifications**: replies and status changes add a bell notice in
  the client's app.

## Run locally

```
flutter pub get
flutter run -d chrome --dart-define-from-file=csr_web.json
```

This is **live production data**: anything you send or change reaches real
clients, so try things on a test client's chat. There is no demo mode; without
`csr_web.json` the dashboard shows an error page. The tests use sample data in
`test/support/demo_data.dart` and never touch live data.

Open it on `localhost`, not `127.0.0.1`: only `localhost` is an authorized
Firebase sign-in domain. In VS Code, both options are in Run and Debug.

## Test

```
flutter analyze
flutter test
```

`flutter analyze` lists "package:flutter/material.dart is deprecated" notices
on Flutter 3.47 and newer. They do not affect the build.

## Build for Hostinger (clicksone.com/team/)

Use PowerShell or Command Prompt:

```
flutter build web --release --base-href /team/ --dart-define-from-file=csr_web.json
```

In Git Bash, put `MSYS_NO_PATHCONV=1 ` in front, or it turns `/team/` into a
Windows path and the build stops.

When it is time to deploy:

1. In the Firebase console, open Authentication > Settings > Authorized
   domains and add `clicksone.com` (and `www.clicksone.com` if the site
   answers there). **Google sign-in and email links do not work on the new
   address until this is done.**
2. Upload the *contents* of `build/web/` to `public_html/team/`, including the
   hidden `.htaccess` file. Leave the rest of `public_html` alone.
3. Open https://clicksone.com/team/ and sign in both ways.

`.htaccess` affects only the `team` folder: it keeps the website's rewrite
rules out of it and makes browsers check for new versions. For another
address, change `--base-href` (use `/` for the top of a domain). Email links
follow it by themselves.

A build made without `csr_web.json`, or without `CSR_APPROVED_UID` in it,
shows an error page. `CSR_APPROVED_UID` is the user id of the one team
account that may open the dashboard; it must match the id in the Firestore
rules.

## Firebase

- Project: `clicksone`. The web app's settings are in `csr_web.json`. These
  are public client settings, not secrets; the Firestore rules protect the
  data. Never add service-account keys to this project.
- Access: the signed-in user's `team/{uid}` document must have
  `role: "admin"` and `active: true`, and the email must be verified. The
  login email is
  `csrAccountEmail` in `lib/csr/data/csr_auth.dart`.
- Session: the dashboard uses its own named Firebase app, `clicksone-csr`
  (`csrFirebaseAppName`), so staff and client logins on the same domain stay
  separate. The website and client dashboard use the default app.
- Security rules and indexes are **not** in this project. They live in the
  mobile app's repository (`frontend/firestore.rules`) and are deployed from
  there.

### Data shared with the mobile app

Changing any of these names or fields breaks the mobile app.

| Collection | Dashboard use |
| --- | --- |
| `orders` | Reads; updates `status`, `updatedAt` |
| `conversations` | Reads; updates last message, unread counts, `teamTypingAt` |
| `conversations/{id}/messages` | Reads; adds team messages; sets own reaction |
| `conversations/{id}/attachments/{id}/parts` | Photo and file bytes, in pieces |
| `users` | Reads client names and emails |
| `users/{uid}/notifications` | Adds order and reply notices |
| `team`, `teamInvites` | Checks access; team management (see limitations) |
| `offers` | Adds custom offers; withdraws them; marks answers as seen |
| `teamQuickReplies` | The team's saved quick replies |
| `services` | Reads the services for Create an offer |

### Attachment size

The team and clients can send files of up to 5 MB each. Larger files are
rejected before upload. Failed sends can be retried from the chat composer.

## Folders

```
lib/main.dart                 Entry point and Firebase start-up
lib/csr/csr_app.dart          App, sign-in gate and sign-in page
lib/csr/data/                 Auth, Firestore repository, models
lib/csr/screens/              The one page: shell, client list, chat, details,
                              offer dialogs, emoji and quick replies, bell
lib/features/messages/        Attachments, reactions, conversation model
lib/features/orders/models/   Order model and statuses
lib/app, lib/core, lib/shared Theme, colors, icons, loading dots
assets/                       Emblem and Phosphor icon font
web/                          HTML shell, manifest, icons, .htaccess
test/                         Dashboard tests (fake Firestore, no live data)
```

## What changed from the source

- `lib/main_csr.dart` is now `lib/main.dart`.
- Sign-in and invite links keep the folder the dashboard is hosted in. Before,
  they always opened the top of the domain.
- Without Firebase settings the dashboard shows an error; there is no demo
  mode (sample data lives in `test/support/` for the tests only).
- Phone-only code (camera, Photos, share sheet, in-app purchases) was removed.
  The dashboard never ran it in a browser.
- The browser title and manifest say "Clicksone CSR".

## Known limitations

- `clicksone.com` is not an authorized Firebase domain yet (checked
  24 Dec 2026).
- Team management (add, invite, switch off) exists in the repository code but
  has no screen, as in the source. Invited people could not finish signing in
  either: the sign-in page accepts only the one Clicksone Gmail.
- Prices and packages cannot be edited here.
- Lists load the latest 300 orders, 300 chats and up to 1,000 clients.
- Clients who have not opened a recent app version show as "Client".
- The favicon and app icons are the ones from the source `web/` folder.
