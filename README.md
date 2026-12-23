# Leavexa

Faculty leave management for Leading University. A Flutter app talks to a Node.js REST API, and the API keeps the data in MySQL. Firebase checks the logins and delivers the notifications.

| Part | Technology |
| --- | --- |
| App | Flutter |
| Backend | Node.js, Express |
| Database | MySQL |
| Login | Firebase Authentication (email and Google) |
| Notifications | Firebase Cloud Messaging |

## Roles

- **Faculty** registers, applies for leave and sees the balance.
- **Department Head** forwards or rejects the requests of the own department.
- **Registrar / Dean** gives the final decision.
- **Admin** approves new faculty and manages staff, departments and yearly leave days.

## Run the app

Start the backend first (see its own README). Put these two files from your Firebase project in place:

- `lib/firebase_options.dart`
- `android/app/google-services.json`

Then connect an Android phone by USB:

```bash
flutter pub get
adb reverse tcp:3000 tcp:3000
flutter run --dart-define=API_URL=http://localhost:3000/api
```

The Android emulator needs no `API_URL`. It uses `http://10.0.2.2:3000/api`.

## Test

```bash
flutter test test/screens test/models test/services test/widget_test.dart
```

## Build an APK

```bash
flutter build apk --release --dart-define=API_URL=https://your-domain/api
```

Without `android/key.properties` the APK is signed with the debug key.

## Folders

| Folder | Content |
| --- | --- |
| `lib/screens` | Screens |
| `lib/widgets` | Shared parts of the screens |
| `lib/services` | API calls, login, notifications, files |
| `lib/repositories` | Turns API answers into models |
| `lib/models` | Data classes |
| `lib/core` | Theme, routes, validation |
