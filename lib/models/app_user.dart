// The signed-in account, as the rest of the app sees it. Screens use this
// instead of the Firebase User type, so only the auth service knows Firebase.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    this.displayName = '',
  });

  // The Firebase Authentication user id. Every user-owned record in
  // Firestore is linked to this value.
  final String uid;
  final String email;
  final String displayName;

  @override
  bool operator ==(Object other) {
    return other is AppUser &&
        other.uid == uid &&
        other.email == email &&
        other.displayName == displayName;
  }

  @override
  int get hashCode => Object.hash(uid, email, displayName);
}
