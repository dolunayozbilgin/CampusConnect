# CampusConnect

CampusConnect is a Flutter mobile application that helps university students discover campus events and connect with people who share their interests. Students can browse, create and join events, see who is attending, and discuss events with other attendees — all in one place instead of scattered club pages and group chats.

Developed for **CS310 – Mobile Application Development**, Sabancı University.

## Group Details

**Group number:** 40

| Name | Student ID |
| --- | --- |
| Dolunay Özbilgin | 32691 |
| Senih Kırmaç | 32426 |
| Emre Aksoy | 31977 |
| Alp Gül | 32452 |
| Karya Sert | 34317 |

## Tech Stack

- Flutter (Dart)
- Provider (state management)
- Firebase Authentication
- Cloud Firestore
- SharedPreferences (local user settings)

## Running the App

**Flutter version:** 3.50.0 (stable channel, Dart 3.14.0; compatible with Flutter 3.47.7+)

1. Install Flutter 3.47.7 or newer and check the setup with `flutter doctor`.
2. Clone the repository and open the project folder:
   ```bash
   git clone https://github.com/dolunayozbilgin/campusconnect.git
   cd campusconnect
   ```
3. Get the packages:
   ```bash
   flutter pub get
   ```
4. Start an Android emulator or iOS simulator, then run:
   ```bash
   flutter run
   ```

To run the widget tests:
```bash
flutter test
```

## Firebase setup

The app uses one Firebase project for Authentication and Cloud Firestore. The
Firebase files the app needs are in the repository, so you normally only run
`flutter pub get` and `flutter run`:

- `lib/firebase_options.dart`
- `android/app/google-services.json`
- `ios/Runner/GoogleService-Info.plist`

Do not commit service account files or private keys. Test account credentials
are in the submission PDF, not in this repository.

### First-time setup of the Firebase project (once, by the project owner)

1. Create a project in the [Firebase console](https://console.firebase.google.com/)
   and register an Android app and an iOS app with the id
   `edu.sabanciuniv.campusconnect`.
2. In **Authentication > Sign-in method**, enable **Email/Password**.
3. In **Firestore Database**, create a database. Each member adds the
   security rules for the collections they own.
4. Install the tools and generate the config from the project root:
   ```bash
   npm install -g firebase-tools
   firebase login
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Choose the project, select Android and iOS, and commit the generated files
   listed above.

### Running on Windows

Flutter plugins need symbolic links on Windows. If `flutter pub get` or
`flutter run` says "Building with plugins requires symlink support", turn on
**Developer Mode** (`start ms-settings:developers`) and run it again.

### Saved settings

The feed remembers the last category chip the user picked (All, Arts, Sports...)
with SharedPreferences (`lib/services/settings_service.dart`), so it opens on the
same category next time.

The last 5 searches typed on the feed are saved too (`recent_searches`). They
show as chips under the search box, and tapping one runs it again. Broken or
missing saved values fall back to 'All' and an empty list. Both saved settings
are cleared on logout (`SettingsService.clearAll`).

### Offline

Firestore keeps a copy of the loaded events on the phone. Without a
connection the feed still shows them, with a "You're offline" banner because
they may be out of date. When the connection is back Firestore sends the new
data and the banner goes away (`EventService.watchOffline`). On logout, the app
also terminates and clears Firestore's local offline cache
(`terminate` + `clearPersistence`) so another user on the same device does not
see the previous user's cached data.

### Sample events

On a debug run, when the feed opens after sign in, the app checks the `events`
collection. If it is empty, the sample events from `lib/data/sample_events.dart`
are written there once under the signed-in user's uid so the write satisfies
`firestore.rules` and the feed is not empty on a fresh Firebase project.

## Authentication

Sign up, log in, log out and password reset use Firebase Authentication with
email and password (enable the **Email/Password** provider in the Firebase
console).

- `lib/services/auth_service.dart` is the only file that talks to
  `FirebaseAuth`. It returns an `AppUser`, enforces a 10-second timeout so
  requests cannot hang forever, and turns Firebase, offline and timeout errors
  into readable messages (wrong password, email already in use, weak password,
  no connection, timeout, too many attempts). After sign out succeeds, it
  clears saved `SettingsService` preferences and the local Firestore cache.
- `lib/providers/auth_provider.dart` keeps the signed-in user for the whole
  app with Provider.
- `lib/screens/auth_gate.dart` is the first screen: a loading indicator while
  the saved session is checked, then the event feed for a signed-in user and
  Login otherwise. A user who reopens the app stays signed in, and after
  logout Back cannot return to the app. The **Log out** button is disabled
  while signing out to prevent double taps.
- `lib/screens/reset_password_screen.dart` sends password reset emails through
  Firebase Authentication (`sendPasswordResetEmail`).

## Firestore Data and Architecture

Firestore layout used across the app:

| Path | Fields | Written by |
| --- | --- | --- |
| `users/{uid}` | `name`, `email`, `major`, `year`, `bio`, `interests`, `createdAt` | Sign up (creates), Edit profile and Complete your profile (update) |
| `events/{eventId}` | `title`, `description`, `category`, `location`, `start`, `end`, `capacity`, `hostName`, `imageUrl`, `createdBy`, `isCancelled`, `attendeeIds`, `createdAt` | Create Event (create), Edit Event (update / cancel / delete), Event Details and My Events (join / leave) |
| `events/{eventId}/comments/{commentId}` | `text`, `authorId`, `authorName`, `createdAt` | Discussion (add, delete own) |

The document id of `users/{uid}` is the Firebase Authentication uid, so each
profile belongs to exactly one account. `major` is shown as Faculty on screen.
Each event keeps its organizer's uid in `createdBy` and attendee uids in
`attendeeIds`. `imageUrl` holds either a cover photo the organizer picked on
the phone (shrunk and stored as a base64 `data:` URL, at most 600 KB) or, when
no photo is picked, a stock photo that matches the event's category. The Event
Feed only lists events that have not ended yet.

- **Models (`lib/models/`):** `AppUser`, `CampusEvent`, `UserProfile`,
  `EventComment` and `EventFilters`. Firestore models convert with
  `fromMap` / `toMap` and guard against missing, null or unexpected field types
  so malformed documents do not crash screens.
- **Services (`lib/services/`):** `AuthService`, `EventService`,
  `AttendanceService`, `AttendeeService`, `ProfileService`, `CommentService`
  and `SettingsService`. Widgets never call Firebase or SharedPreferences
  directly; Firestore writes time out after 10 seconds so poor connectivity
  produces a readable error instead of an endless spinner.
- **State management (`lib/providers/`):** `AuthProvider`, `EventsProvider`,
  `JoinedEventsProvider`, `ProfileProvider` and `CommentsProvider` expose live
  Firestore streams via Provider so changes propagate across screens without
  manual refreshes.
- **Screens & UX states:** Data-loading screens (Event Feed, My Events,
  Attendees, Discussion and Profile) handle loading, empty and error states
  with **Try again** actions. Actions such as creating/updating/cancelling/
  deleting events, joining/leaving, saving a profile, and posting/deleting
  comments show SnackBar feedback.
- **Security rules (`firestore.rules`):** Protects `users/{uid}` (signed-in
  read, owner-only write), `events/{eventId}` (signed-in read; organizer-only
  create, edit, cancel and delete; signed-in students can only add/remove their
  own uid in `attendeeIds` within capacity and while not cancelled) and
  `events/{eventId}/comments/{commentId}` (signed-in read/create under own uid,
  author-only delete). Paste `firestore.rules` into **Firestore Database >
  Rules** in the Firebase console and publish it.

## Testing

Run static analysis and the full automated test suite from the project root:

```bash
flutter analyze
flutter test
```

All unit and widget tests live in `test/` and run completely offline using fake
services in `test/support/` and mocked `SharedPreferences` (no live Firebase or
network connection required). They cover model parsing, auth error/timeout
handling, logout cache and settings cleanup, persistence of the feed category
and recent searches, offline banner behavior, event CRUD, attendance, profile
flows, discussion comments, and double-tap/small-screen stability.

## Release Build

The app version is set to `1.0.0+1` in `pubspec.yaml`. The main Android
manifest (`android/app/src/main/AndroidManifest.xml`) declares the
`android.permission.INTERNET` permission and sets the launcher label to
`CampusConnect`. Custom launcher icons generated from `assets/images/logo.png`
are configured across all `android/app/src/main/res/mipmap-*` densities.

Build a release APK with:

```bash
flutter build apk --release
```

Do not commit generated APKs or custom signing keys to the repository.

## Known Limitations

- Event cover photos uploaded from the device are stored as base64 `data:` URLs
  in Firestore (up to 600 KB) instead of Firebase Storage.
- Write actions (creating/editing/cancelling/deleting events, joining/leaving,
  saving a profile, and posting/deleting comments) require an active internet
  connection and time out after 10 seconds when offline.
- On Flutter Web, calling Firestore `terminate()` / `clearPersistence()` on
  logout requires reloading the page before starting a new session.
