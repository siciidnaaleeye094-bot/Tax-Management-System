# Municipal Tax Management System

The existing Flutter app is configured for Firebase project
`tax-management-system-58db2`. The current Android and Web Firebase apps are
registered to that project, and generated options live in
`lib/firebase_options.dart`; Android native configuration is in
`android/app/google-services.json`.

## Firebase setup status

Cloud Firestore is created in `tax-management-system-58db2`, and
`firestore.rules` has been deployed to that project. Do not select the old
East Africa University project for this app.

In Firebase Console, confirm **Authentication → Sign-in method →
Email/Password** is enabled before registering accounts.

After setup, register the owner through the normal registration screen, then
set that profile's `users/{uid}.role` field to the exact string `owner` in the
new project's Firestore Console. New registrations always write the `user`
role.

Collections:

- `users`: `uid`, `fullName`, `email`, `role`, `createdAt`
- `taxRecords`: `userId`, `title`, `description`, `amount`, `amountPaid`,
  `balance`, `status`, `createdAt`, and optional `dueDate` for the existing UI
- `payments`: `userId`, `taxRecordId`, `amount`, `paymentMethod`,
  `referenceNumber`, `transactionId`, `createdAt`

User payments are simulated for demonstration only. The confirmation screen
does not contact a payment provider or transfer money. A completed simulation
stores its transaction ID and server payment date in the existing `payments`
collection, then updates the linked tax record atomically. Owner-entered
payments continue to use `paymentMethod: "Manual"`.

Publish the updated `firestore.rules` to the configured Firebase project to
allow a signed-in user to create a payment only for their own assigned tax
record. Tax assignment and tax amount changes remain owner-only.
