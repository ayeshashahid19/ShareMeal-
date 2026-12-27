# Testing

Last run: 25 December 2026, Windows 11, Flutter 3.47.2, Android 37 emulator. The backend was the **local Firebase emulators** with the project's real security rules. **Nothing has been tested against a real Firebase project yet.**

## Results

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | 45 of 45 passed (rerun 26 December 2026) |
| Security rules, `npm test` in `backend_tests` | 40 of 40 passed (rerun 26 December 2026) |
| Workflow on the device, `integration_test` | 3 of 3 passed (25 December, before the first-delivery certificate was added) |
| Debug build (x64) | Succeeded |

### What they cover
- **App tests:** form validation, quantities, request and delivery status changes, reservations, certificate limit, search and distance, role guard, repeated taps, loading and error states, small screen with large text.
- **Rule tests:** self-made admins, private profiles, over-reservation, duplicate requests, skipped steps, inflated or repeated delivery counts, 49 and 50 deliveries, private documents.
- **Device tests:** the complete volunteer route up to an approved certificate, self-pickup with cancelling and asking again, and refused actions. They use the app's own repositories.

### Walked through on the emulator (scripted taps, screenshots checked)
Onboarding, sign-in, registration, discovery list and map, quantity error, request, approval, volunteer request, task acceptance, pickup, delivery, receipt, count from 49 to 50, certificate request and approval, notifications, account verification, publishing with a gallery photo, and problem reports.

## Not tested
- A real Firebase project, real phones, and a release build.
- Push notifications and the three Cloud Functions. They load without errors but have never run.
- Taking a photo with the camera, reading the current GPS position, and choosing a point on the map.
- On the device: editing and closing a donation, rejecting requests, submitting verification with a document, suspending accounts, password reset and resolving reports. The rules behind most of these are covered by the rule tests.
- Large amounts of data and poor connections.

## Run the tests

```powershell
cd "C:\Users\Hp Pc\Desktop\ShareMeal_New"
```
```powershell
flutter analyze
```
```powershell
flutter test
```

Rule tests start their own emulators, so stop any that are running:

```powershell
cd backend_tests
```
```powershell
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'; $env:Path = "$env:JAVA_HOME\bin;$env:Path"; npm.cmd test
```

The device test needs the Firebase emulators running, fresh demo data (`npm.cmd run seed`) and an Android emulator. Run it from the project folder:

```powershell
flutter test integration_test --dart-define=USE_EMULATORS=true --dart-define=DEMO_PASSWORD=$((Get-Content backend_tests\.demo-accounts.json | ConvertFrom-Json).password)
```
