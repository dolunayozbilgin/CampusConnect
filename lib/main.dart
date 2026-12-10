import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/joined_events_provider.dart';
import 'providers/profile_provider.dart';
import 'screens/auth_gate.dart';
import 'services/attendance_service.dart';
import 'services/attendee_service.dart';
import 'services/auth_service.dart';
import 'services/comment_service.dart';
import 'services/event_service.dart';
import 'services/profile_service.dart';
import 'utils/app_colors.dart';

Future<void> main() async {
  // Firebase needs the Flutter bindings ready before it starts.
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    // Shared state lives above MaterialApp so every screen and route can
    // reach it. Other providers are added to this list.
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(FirebaseAuthService()),
        ),
        // Below AuthProvider, because it needs to know who is signed in.
        ChangeNotifierProvider(
          create: (context) => JoinedEventsProvider(
            context.read<AuthProvider>(),
            FirestoreAttendanceService(),
          ),
        ),
        // Attendees reads who is going to an event through this service.
        Provider<AttendeeService>(create: (_) => FirestoreAttendeeService()),
        // The feed reads its events from Firestore through this service.
        Provider<EventService>(create: (_) => FirestoreEventService()),
        // One comment service for the whole app; each Discussion screen
        // builds its own CommentsProvider on top of it.
        Provider<CommentService>(create: (_) => FirestoreCommentService()),
        // The profile follows whoever AuthProvider says is signed in.
        ChangeNotifierProxyProvider<AuthProvider, ProfileProvider>(
          // Not lazy, so the profile is already loading when someone signs
          // in, before they open the Profile tab or post a comment.
          lazy: false,
          create: (_) => ProfileProvider(FirestoreProfileService()),
          update: (_, auth, profile) => profile!..updateUser(auth.user),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CampusConnect',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          surface: AppColors.background,
          error: AppColors.error,
        ),
        scaffoldBackgroundColor: AppColors.background,

        // Every TextField in the app gets this style
        inputDecorationTheme: InputDecorationThemeData(
          filled: true,
          fillColor: AppColors.surface,
          hintStyle: const TextStyle(color: AppColors.textHint, fontSize: 14),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.error),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.error, width: 1.5),
          ),
        ),

        // Every FilledButton in the app gets this style
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),

      // Login or the event feed, depending on whether someone is signed in.
      home: const AuthGate(),
    );
  }
}
