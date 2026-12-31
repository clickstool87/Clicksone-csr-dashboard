# Website inquiries

Zubaria owns the form and website backend. The CSR inbox watches the shared
ClicksOne project by default. Use CSR_WEBSITE_INQUIRIES=false only to disable it.

1. Validate and rate-limit the website form server-side. After a successful
   submission, create one Firestore document at websiteInquiries/{submissionId}
   using a trusted backend. Use a stable ID for retries and create only once.
   Never overwrite read/contact state. Do not expose an admin key on the website.
2. Send string fields name, service, message and at least one of email or phone.
   Set createdAt to a Firestore server timestamp and teamSeen to false.
   Leave contactedAt absent. No client account is needed. Do not send a
   second chat message or notification for the submission.
3. Opening a row sets teamSeen to true. The unread badge belongs to Inquiries
   alone. New means not contacted yet, including previously viewed inquiries.
   Reply by email opens a draft in the default mail application. Staff can
   copy the contact instead. Mark contacted sets contactedAt to server time
   and teamSeen to true. These fields are shared across staff sessions.
4. Keep CSR open and interact once to allow browser sound. Both incoming
   inquiries and regular notifications use the same double bell. Opening
   the panel, changing a status or refreshing should not replay old alerts.
5. Joint test after the form is connected: submit one internal inquiry,
   verify the inquiry badge and sound, check the regular bell is unchanged,
   open the inquiry, verify the mail draft recipient, then mark contacted
   and check the Contacted tab after refresh.
