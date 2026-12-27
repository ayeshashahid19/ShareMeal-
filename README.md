# ShareMeal: Food Waste & Donation Network

ShareMeal is an Android app that connects restaurants with surplus food to NGOs that distribute it. Volunteers carry the food and earn a certificate for their first verified delivery and another after 50.

- Set up the backend: [FIREBASE_SETUP.md](FIREBASE_SETUP.md)
- How it is built, with demonstration notes: [ARCHITECTURE.md](ARCHITECTURE.md)
- What was tested: [TESTING.md](TESTING.md)
- What is finished and what is not: [PROJECT_STATUS.md](PROJECT_STATUS.md)

## Features

| Role | Can do |
|---|---|
| Restaurant | Publish, edit and close donations; approve or reject requests; follow collection; see history |
| NGO | Find food by search, category, distance or map; request a quantity; choose self-pickup or a volunteer; confirm receipt |
| Volunteer | See open tasks; accept, decline or give up a task; confirm pickup; submit delivery proof; request a certificate |
| Admin | Verify and suspend accounts; monitor all activity; handle reports; review certificates; see statistics |

Everyone also has onboarding, a profile, account verification, notifications, settings, help and problem reports.

## Technology

Flutter 3.47.2 and Dart 3.13, Firebase (Authentication, Firestore, Storage, Cloud Functions, Cloud Messaging), Provider, go_router, flutter_map with OpenStreetMap, and Geolocator.

## Run it

Needs Flutter at `D:\fike\flutter`, the Android SDK at `C:\Android\Sdk`, and an emulator or phone.

```powershell
cd "C:\Users\Hp Pc\Desktop\ShareMeal_New"
```
```powershell
flutter pub get
```
```powershell
flutter emulators --launch Medium_Phone_API_37.0
```

To try the app without a Firebase account, follow **section A** of [FIREBASE_SETUP.md](FIREBASE_SETUP.md). After connecting your own project, use:

```powershell
flutter run
```

**In Android Studio:** open the `ShareMeal_New` folder, choose the emulator in the toolbar and press **Run**. For the local emulators, first add `--dart-define=USE_EMULATORS=true` under **Run → Edit Configurations → main.dart → Additional run args**.

## Demo accounts

No passwords are stored in this project. For the local emulators, `npm.cmd run seed` creates `restaurant@`, `ngo@`, `volunteer@`, `admin@` and `newngo@sharemeal.test`, and writes a random password to `backend_tests/.demo-accounts.json`. For a real project, register accounts in the app and promote one to admin as described in FIREBASE_SETUP.md.

## Folder structure

```text
lib/
  config/        Build switches and Firebase start-up
  theme/         Colours, spacing and component styles
  models/        Data classes and status values
  domain/        Business rules in plain Dart (no Firebase)
  repositories/  All Firestore and Auth access
  services/      Photos, location and push notifications
  providers/     Session state: who is signed in
  routing/       Pages and the role guard
  utils/         Validation, formatting and error messages
  widgets/       Reusable interface parts and maps
  screens/       general, shared, restaurant, ngo, volunteer, admin
test/               Unit and widget tests
integration_test/   Full workflow on a device
backend_tests/      Security-rule tests, emulators and demo data
functions/          Optional Cloud Functions
firestore.rules     Server-side permissions and business rules
storage.rules       Upload permissions
```
