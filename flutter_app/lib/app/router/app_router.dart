import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/auth_screen.dart';
import '../../features/cart/presentation/screens/cart_screen.dart';
import '../../features/catalog/presentation/screens/catalog_screen.dart';
import '../../features/checkout/presentation/screens/checkout_screen.dart';
import '../../features/checkout/presentation/screens/khqr_payment_screen.dart';
import '../../features/checkout/presentation/screens/order_success_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/orders/domain/entities/order_entity.dart';
import '../../features/orders/presentation/screens/order_detail_screen.dart';
import '../../features/orders/presentation/screens/orders_screen.dart';
import '../../features/product_detail/presentation/screens/product_detail_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/scan/presentation/screens/product_scan_screen.dart';
import '../../features/wishlist/presentation/screens/wishlist_screen.dart';
import '../../shared/widgets/main_shell.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    // StatefulShellRoute preserves all 5 tab states and scroll positions via IndexedStack
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => MainShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              name: 'home',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/catalog',
              name: 'catalog',
              builder: (context, state) => const CatalogScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/scan',
              name: 'scan',
              builder: (context, state) => const ProductScanScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/wishlist',
              name: 'wishlist',
              builder: (context, state) => const WishlistScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              name: 'profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),

    // Track order alias & routes (Track order accessible from Profile)
    GoRoute(
      path: '/orders',
      name: 'orders',
      builder: (context, state) => const OrdersScreen(),
    ),
    GoRoute(
      path: '/track-order',
      redirect: (context, state) => '/orders',
    ),
    GoRoute(
      path: '/cart',
      name: 'cart',
      builder: (context, state) => const CartScreen(),
    ),
    GoRoute(
      path: '/menu',
      redirect: (context, state) => '/catalog',
    ),

    // Customer Auth Routes (Same as Web Auth)
    GoRoute(
      path: '/auth',
      name: 'auth',
      builder: (context, state) {
        final modeParam = state.uri.queryParameters['mode'];
        final initialMode = modeParam == 'register'
            ? AuthMode.register
            : modeParam == 'verify'
                ? AuthMode.verify
                : AuthMode.login;
        return AuthScreen(initialMode: initialMode);
      },
    ),
    GoRoute(
      path: '/login',
      redirect: (context, state) => '/auth?mode=login',
    ),
    GoRoute(
      path: '/register',
      redirect: (context, state) => '/auth?mode=register',
    ),

    // Fullscreen Feature Routes
    GoRoute(
      path: '/product/:id',
      name: 'product_detail',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return ProductDetailScreen(productId: id);
      },
    ),
    GoRoute(
      path: '/checkout',
      name: 'checkout',
      builder: (context, state) => const CheckoutScreen(),
    ),
    GoRoute(
      path: '/khqr-payment',
      name: 'khqr_payment',
      builder: (context, state) {
        final order = state.extra as OrderEntity;
        return KhqrPaymentScreen(order: order);
      },
    ),
    GoRoute(
      path: '/order-success/:id',
      name: 'order_success',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return OrderSuccessScreen(orderId: id);
      },
    ),
    GoRoute(
      path: '/order-detail/:id',
      name: 'order_detail',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return OrderDetailScreen(orderId: id);
      },
    ),
  ],
  errorBuilder: (context, state) => Scaffold(
    body: Center(
      child: Text('ទំព័ររកមិនឃើញ: ${state.error}'),
    ),
  ),
);
