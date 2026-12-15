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
  `referenceNumber`, `createdAt`

The payment form collects only an amount, so the existing screen records
`paymentMethod: "Manual"` and an empty reference number.
