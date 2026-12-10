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
- Firebase Authentication, Cloud Firestore, Firebase Storage

## Running the App

**Flutter version:** 3.47.7 (stable channel, Dart 3.13.5)

1. Install Flutter 3.47.7 and check the setup with `flutter doctor`.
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

### Sample events

On a debug run, when the feed opens after sign in, the app checks the `events`
collection. If it is empty, the sample events from `lib/data/sample_events.dart`
are written there once, so the feed is not empty on a fresh Firebase project.

## Authentication

Sign up, log in and log out use Firebase Authentication with email and
password (enable the **Email/Password** provider in the Firebase console).

- `lib/services/auth_service.dart` is the only file that talks to
  `FirebaseAuth`. It returns an `AppUser` and turns Firebase errors into
  readable messages (wrong password, email already in use, weak password, no
  connection, too many attempts).
- `lib/providers/auth_provider.dart` keeps the signed-in user for the whole
  app with Provider.
- `lib/screens/auth_gate.dart` is the first screen: a loading indicator while
  the saved session is checked, then the event feed for a signed-in user and
  Login otherwise. A user who reopens the app stays signed in, and after
  logout Back cannot return to the app.

The data in the rest of the app is still placeholder data until each screen is
connected to Cloud Firestore in the other Step 3 branches.

## Profile and Discussion data

Firestore layout used by these screens:

| Path | Fields | Written by |
| --- | --- | --- |
| `users/{uid}` | `name`, `email`, `major`, `year`, `bio`, `interests`, `createdAt` | Sign up (creates), Edit profile and Complete your profile (update) |
| `events/{eventId}/comments/{commentId}` | `text`, `authorId`, `authorName`, `createdAt` | Discussion (add, delete own) |

The document id of `users/{uid}` is the Firebase Authentication uid, so each
profile belongs to exactly one account. `major` is shown as Faculty on screen.

- **Models:** `lib/models/user_profile.dart` and `lib/models/event_comment.dart`
  convert to and from Firestore maps with `fromMap` / `toMap`. Missing or
  wrong fields fall back to empty values instead of crashing.
- **Services:** `lib/services/profile_service.dart` and
  `lib/services/comment_service.dart` are the only files that touch Firestore
  for this data. Writes time out after 10 seconds so a bad connection shows an
  error instead of an endless spinner.
- **State:** `ProfileProvider` follows the signed-in user from `AuthProvider`
  and listens to their `users/{uid}` document, so a saved edit shows up on the
  Profile tab and in new comments right away. Each Discussion screen creates a
  `CommentsProvider` that listens to the event's comments; Event Details shows
  the same live count.
- **Screens:** Profile and Discussion show a loading indicator, an empty
  message and an error message with **Try again**. Saving a profile, posting
  and deleting a comment show a SnackBar.
- **Security rules:** `firestore.rules` lets signed-in users read profiles and
  comments, write only their own profile, post comments only under their own
  uid and delete only their own comments. Paste the file into
  **Firestore Database > Rules** in the Firebase console and publish it.
