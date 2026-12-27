# Connecting ShareMeal to Firebase

ShareMeal is **not connected to a real Firebase project yet**. `lib/firebase_options.dart` is a placeholder, so a normal run shows "Firebase setup required". You have two options:

| | A. Local emulators | B. Your own Firebase project |
|---|---|---|
| Needs a Google account | No | Yes |
| Data | Local demo data, lost when the emulators stop | Real and permanent |
| Works on a real phone | Not with these commands | Yes |
| Good for | Development, offline demo | The final app |

## A. Local emulators

Needs Node.js and Android Studio, both already installed on this PC. Close other large programs first.

**Terminal 1: start the emulators and leave it open**

```powershell
cd "C:\Users\Hp Pc\Desktop\ShareMeal_New\backend_tests"
```
```powershell
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'; $env:Path = "$env:JAVA_HOME\bin;$env:Path"; npm.cmd run emulators
```

On another PC, run `npm.cmd install` in `backend_tests` once first.

**Terminal 2: add demo accounts and food, then run the app**

```powershell
cd "C:\Users\Hp Pc\Desktop\ShareMeal_New\backend_tests"
```
```powershell
npm.cmd run seed
```
```powershell
cd ..
```
```powershell
flutter run --dart-define=USE_EMULATORS=true
```

The seed command writes the demo emails and a random password to `backend_tests/.demo-accounts.json`. You can inspect all data at <http://127.0.0.1:4000>.

## B. Your own Firebase project

### 1. Create the project
1. Open <https://console.firebase.google.com> and sign in.
2. Click **Create a project**, name it `ShareMeal` and finish. Google Analytics is not needed.

### 2. Turn on Authentication
1. **Build → Authentication → Get started**.
2. **Sign-in method → Email/Password → Enable → Save**.

### 3. Create the database
1. **Build → Firestore Database → Create database**.
2. Choose a location near your users. **It cannot be changed later.**
3. Choose **production mode**. The project's own rules are deployed in step 5.

### 4. Register the Android app
Install the two command-line tools once:

```powershell
npm.cmd install -g firebase-tools
```
```powershell
dart pub global activate flutterfire_cli
```

Sign in. A browser window opens:

```powershell
firebase.cmd login
```

Then, in the ShareMeal_New folder:

```powershell
& "$env:LOCALAPPDATA\Pub\Cache\bin\flutterfire.bat" configure --platforms=android --android-package-name=com.sharemeal.sharemeal
```

Choose your project. This registers the app, replaces `lib/firebase_options.dart` and creates `android/app/google-services.json`. If it asks to overwrite `firebase_options.dart`, answer yes. These files identify the project; they are not passwords. **Never** add a *service account key* to the app.

### 5. Deploy the security rules (required)
Without this step the app cannot read or write anything.

```powershell
firebase.cmd use --add
```
```powershell
firebase.cmd deploy --only firestore
```

### 6. Create the first admin
Nobody can register as admin, by design.
1. Register a normal account in the app.
2. In the console open **Firestore Database → users →** your document.
3. Change `role` to `admin` and `verificationStatus` to `verified`.

That account can now verify all others in the app.

### 7. Optional features that need the Blaze plan
Cloud Storage and Cloud Functions require the pay-as-you-go **Blaze** plan and a payment card. It has a free allowance, but set a budget alert.

| Feature | Without Blaze |
|---|---|
| Food, proof and document photos (Storage) | The app offers to continue without the photo |
| Push notifications (Functions) | In-app notifications still work |
| "New task" alerts to volunteers (Functions) | Tasks still appear live in the Tasks tab |
| Automatic closing of expired donations (Functions) | Expired food is already hidden and cannot be requested |

**Everything else works on the free Spark plan**, including reservations, verified delivery counts and certificates, because the security rules enforce them.

After upgrading, open **Build → Storage → Get started**, then:

```powershell
firebase.cmd deploy --only storage
```
```powershell
firebase.cmd deploy --only functions
```

The first Storage deployment may ask to let Storage rules read Firestore. Answer yes: this is how admins can open verification documents.

### 8. Run

```powershell
flutter run
```
