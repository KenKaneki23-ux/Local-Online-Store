import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/registration_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/dashboard/presentation/screens/shop_details_screen.dart';
import '../../features/cart/presentation/screens/cart_screen.dart';
import '../../features/checkout/presentation/screens/checkout_screen.dart';
import '../../features/dashboard/data/models.dart';
import '../../features/payment/presentation/screens/payment_screen.dart';
import '../../features/orders/presentation/screens/order_success_screen.dart';
import '../../features/orders/presentation/screens/order_tracking_screen.dart';
import '../../features/orders/presentation/screens/order_history_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/profile/presentation/screens/address_management_screen.dart';
import '../../features/dashboard/presentation/screens/product_details_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import 'scaffold_with_navbar.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    // ── Unauthenticated routes ────────────────────────────────────────────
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

    // ── Shell: bottom-nav tabs ────────────────────────────────────────────
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          ScaffoldWithNavBar(navigationShell: navigationShell),
      branches: [
        // Tab 0 — Home
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const DashboardScreen(),
              routes: [
                GoRoute(
                  path: 'shop',
                  builder: (context, state) {
                    final shop = state.extra as Shop;
                    return ShopDetailsScreen(shop: shop);
                  },
                  routes: [
                    GoRoute(
                      path: 'product',
                      builder: (context, state) {
                        final product = state.extra as Product;
                        return ProductDetailsScreen(product: product);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),

        // Tab 1 — Orders
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/orders',
              builder: (context, state) => const OrderHistoryScreen(),
              routes: [
                GoRoute(
                  path: 'tracking',
                  builder: (context, state) {
                    final orderId = state.extra as String?;
                    return OrderTrackingScreen(orderId: orderId);
                  },
                ),
              ],
            ),
          ],
        ),

        // Tab 2 — Cart
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/cart',
              builder: (context, state) => const CartScreen(),
              routes: [
                GoRoute(
                  path: 'checkout',
                  builder: (context, state) => const CheckoutScreen(),
                  routes: [
                    GoRoute(
                      path: 'payment',
                      builder: (context, state) {
                        final paymentDetails =
                            state.extra as Map<String, dynamic>? ?? {};
                        final amount =
                            paymentDetails['amount'] as double? ?? 0.0;
                        final deliveryAddress =
                            paymentDetails['deliveryAddress'] as String? ?? '';
                        final deliveryCoordinates =
                            paymentDetails['deliveryCoordinates'] as String?;
                        return PaymentScreen(
                          amount: amount,
                          deliveryAddress: deliveryAddress,
                          deliveryCoordinates: deliveryCoordinates,
                        );
                      },
                    ),
                    GoRoute(
                      path: 'success',
                      builder: (context, state) {
                        final orderId = state.extra as String?;
                        return OrderSuccessScreen(orderId: orderId);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),

        // Tab 3 — Profile
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
              routes: [
                GoRoute(
                  path: 'addresses',
                  builder: (context, state) => const AddressManagementScreen(),
                ),
                GoRoute(
                  path: 'notifications',
                  builder: (context, state) => const NotificationsScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
