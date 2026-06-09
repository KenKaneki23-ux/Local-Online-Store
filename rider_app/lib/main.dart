import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:rider_app/firebase_options.dart';
import 'package:rider_app/core/theme/app_theme.dart';
import 'package:rider_app/core/routing/app_router.dart';
import 'package:rider_app/core/services/location_tracker_service.dart';
import 'package:rider_app/features/auth/presentation/providers/auth_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  await dotenv.load(fileName: '.env');

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
  }

  runApp(
    const ProviderScope(
      child: RiderApp(),
    ),
  );
}

class RiderApp extends ConsumerWidget {
  const RiderApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Start/stop location tracking based on auth state.
    // Requirement 4.2
    ref.listen<bool>(authStateProvider, (previous, isAuthenticated) {
      if (!isAuthenticated) {
        ref.read(locationTrackerProvider).stopTracking();
      }
    });

    return MaterialApp.router(
      title: 'Local Store Rider',
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
