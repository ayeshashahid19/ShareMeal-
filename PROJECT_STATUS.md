# Project status

## Working (on the local Firebase emulators)
- Accounts, roles, profiles, verification and suspension
- Restaurant: publish with photo, edit, close, approve, reject, history
- NGO: search, filters, map, requests, self-pickup, volunteer delivery, receipt
- Volunteer: tasks, delivery steps, proof, verified count, certificate
- Admin: statistics, users, activity, reports, certificates
- In-app notifications, help, reports and settings
- Security rules for all data

See [TESTING.md](TESTING.md) for what was and was not exercised on a device.

## Partly finished
| Feature | State |
|---|---|
| Push notifications | Code written, never run. Needs a real project on the Blaze plan |
| Cloud Functions | Three optional functions written, never deployed |
| Delivery route | Markers and a straight line with distance. No road directions |
| Certificate | Shown in the app. No PDF export |

## Needs you
1. Create and connect a Firebase project: [FIREBASE_SETUP.md](FIREBASE_SETUP.md), section B.
2. Accept the Android licences: `flutter doctor --android-licenses`.
3. Decide on the Blaze plan. Without it, photos and push notifications are unavailable; everything else works.
4. Create your own signing key before publishing. Release builds currently use the debug key.

## Known limitations
- Lists load at most 200 to 300 items, and distance is filtered on the phone. This is fine for a demonstration, not for thousands of donations.
- An NGO has one request per donation. After a rejection it cannot ask again; after cancelling it can.
- If the pickup deadline passes, already reserved food stays reserved until the NGO confirms or cancels.
- A volunteer who has collected food cannot hand the task back. Use a problem report.
- Email addresses are not verified.
- The public OpenStreetMap server is for light use. A published app needs its own tile provider.
