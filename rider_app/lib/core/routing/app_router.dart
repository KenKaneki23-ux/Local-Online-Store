import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rider_app/features/assignments/models/assignment_model.dart';
import 'package:rider_app/features/auth/presentation/screens/splash_screen.dart';
import 'package:rider_app/features/auth/presentation/screens/login_screen.dart';
import 'package:rider_app/features/auth/presentation/screens/registration_screen.dart';
import 'package:rider_app/features/dashboard/presentation/screens/home_screen.dart';
import 'package:rider_app/features/map/presentation/screens/map_screen.dart';
import 'package:rider_app/features/profile/presentation/screens/profile_screen.dart';
import 'package:rider_app/features/wallet/presentation/screens/wallet_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegistrationScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/wallet',
      builder: (context, state) => const WalletScreen(),
    ),
    // Map screen — receives AssignmentModel via route extra
    // Requirements: 1.2
    GoRoute(
      path: '/map',
      builder: (context, state) {
        final assignment = state.extra as AssignmentModel;
        return MapScreen(assignment: assignment);
      },
    ),
  ],
);
