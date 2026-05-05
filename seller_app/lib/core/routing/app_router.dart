import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:seller_app/features/auth/presentation/screens/login_screen.dart';
import 'package:seller_app/features/auth/presentation/screens/registration_screen.dart';
import 'package:seller_app/features/dashboard/presentation/screens/home_screen.dart';
import 'package:seller_app/features/products/presentation/screens/product_list_screen.dart';
import 'package:seller_app/features/products/presentation/screens/add_edit_product_screen.dart';
import 'package:seller_app/features/products/data/product_model.dart';
import 'package:seller_app/features/orders/presentation/screens/order_dashboard_screen.dart';
import 'package:seller_app/features/orders/presentation/screens/order_details_screen.dart';
import 'package:seller_app/features/orders/data/order_model.dart';
import 'package:seller_app/features/auth/presentation/screens/splash_screen.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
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
      path: '/add_product',
      builder: (context, state) => const AddEditProductScreen(),
    ),
    GoRoute(
      path: '/edit_product',
      builder: (context, state) {
        final product = state.extra as Product;
        return AddEditProductScreen(product: product);
      },
    ),
    GoRoute(
      path: '/order_details',
      builder: (context, state) {
        final order = state.extra as Order;
        return OrderDetailsScreen(order: order);
      },
    ),
  ],
);
