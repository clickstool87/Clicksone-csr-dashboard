# Website inquiries and CSR alerts

Zubaria owns the website form. Zainab owns the CSR listener. Proposed integration
for the shared ClicksOne Firebase project, pending website implementation.

1. Validate and rate-limit submissions on the website backend. Save one
   document per successful submission at `websiteInquiries/{submissionId}`
   using a trusted backend. Reuse the submission ID on retries. Keep admin
   credentials out of browser code. Do not grant anonymous database access.
2. Write string fields `name`, `message` and at least one of `email` or
   `phone`. Include `createdAt` (Firestore server timestamp) and
   `teamSeen: false` (boolean). No client login or user ID is required.
3. Review and deploy the team-only rules from the mobile project before
   building CSR with `--dart-define=CSR_WEBSITE_INQUIRIES=true`. The feature
   is off until then. If the website uses a different destination, adapt
   the listener or add a backend bridge. Avoid also posting the same event
   as a chat, to prevent duplicate notifications.
4. Keep CSR open. Click the speaker to enable/test alerts, or hold to
   preview. Click again to mute. A new unread inquiry appears in the bell.
   Open it and select Mark as read to acknowledge it for the whole team.
   Closing without acknowledgment keeps it available.
5. Joint test with an internal submission. Check the bell and sound once,
   refresh without replay, and verify acknowledgment across two staff sessions.
   Browser audio requires interaction and an unmuted tab/device. This is an
   in-page sound, not a push notification for a closed or suspended tab.
