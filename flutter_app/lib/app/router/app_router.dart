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
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/wishlist/presentation/screens/wishlist_screen.dart';
import '../../shared/widgets/main_shell.dart';

CustomTransitionPage<void> _smoothSlidePage(
  GoRouterState state,
  Widget child,
) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 230),
    reverseTransitionDuration: const Duration(milliseconds: 190),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curved),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _SmoothBranchStack extends StatefulWidget {
  final int currentIndex;
  final List<Widget> children;

  const _SmoothBranchStack({
    required this.currentIndex,
    required this.children,
  });

  @override
  State<_SmoothBranchStack> createState() => _SmoothBranchStackState();
}

class _SmoothBranchStackState extends State<_SmoothBranchStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curvedAnimation;
  late final Animation<double> _opacityAnimation;
  double _slideDirection = 1.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 210),
      value: 1.0,
    );
    _curvedAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacityAnimation = Tween<double>(begin: 0.72, end: 1.0).animate(
      _curvedAnimation,
    );
  }

  @override
  void didUpdateWidget(covariant _SmoothBranchStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _slideDirection = widget.currentIndex >= oldWidget.currentIndex ? 1.0 : -1.0;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stack = IndexedStack(
      index: widget.currentIndex,
      children: List.generate(widget.children.length, (index) {
        final isActive = index == widget.currentIndex;
        return Offstage(
          offstage: !isActive,
          child: TickerMode(
            enabled: isActive,
            child: RepaintBoundary(child: widget.children[index]),
          ),
        );
      }),
    );

    if (MediaQuery.disableAnimationsOf(context)) return stack;

    return FadeTransition(
      opacity: _opacityAnimation,
      child: AnimatedBuilder(
        animation: _curvedAnimation,
        builder: (context, child) {
          final dx = (1.0 - _curvedAnimation.value) * 14.0 * _slideDirection;
          return Transform.translate(
            offset: Offset(dx, 0),
            child: child,
          );
        },
        child: stack,
      ),
    );
  }
}

final appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      name: 'splash',
      builder: (context, state) => const SplashScreen(),
    ),
    // StatefulShellRoute preserves all tab states while fading smoothly between branches
    StatefulShellRoute(
      navigatorContainerBuilder: (context, navigationShell, children) {
        return _SmoothBranchStack(
          currentIndex: navigationShell.currentIndex,
          children: children,
        );
      },
      builder: (context, state, navigationShell) =>
          MainShell(navigationShell: navigationShell),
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

    // Track order alias & routes
    GoRoute(
      path: '/orders',
      name: 'orders',
      pageBuilder: (context, state) =>
          _smoothSlidePage(state, const OrdersScreen()),
    ),
    GoRoute(
      path: '/track-order',
      redirect: (context, state) => '/orders',
    ),
    GoRoute(
      path: '/cart',
      name: 'cart',
      pageBuilder: (context, state) =>
          _smoothSlidePage(state, const CartScreen()),
    ),
    GoRoute(
      path: '/menu',
      redirect: (context, state) => '/catalog',
    ),

    // Customer Auth Routes
    GoRoute(
      path: '/auth',
      name: 'auth',
      pageBuilder: (context, state) {
        final modeParam = state.uri.queryParameters['mode'];
        final initialMode = modeParam == 'register'
            ? AuthMode.register
            : modeParam == 'verify'
                ? AuthMode.verify
                : AuthMode.login;
        return _smoothSlidePage(state, AuthScreen(initialMode: initialMode));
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

    // Fullscreen Feature Routes with smooth slide+fade transitions
    GoRoute(
      path: '/product/:id',
      name: 'product_detail',
      pageBuilder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return _smoothSlidePage(state, ProductDetailScreen(productId: id));
      },
    ),
    GoRoute(
      path: '/checkout',
      name: 'checkout',
      pageBuilder: (context, state) =>
          _smoothSlidePage(state, const CheckoutScreen()),
    ),
    GoRoute(
      path: '/khqr-payment',
      name: 'khqr_payment',
      pageBuilder: (context, state) {
        final order = state.extra as OrderEntity;
        return _smoothSlidePage(state, KhqrPaymentScreen(order: order));
      },
    ),
    GoRoute(
      path: '/order-success/:id',
      name: 'order_success',
      pageBuilder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return _smoothSlidePage(state, OrderSuccessScreen(orderId: id));
      },
    ),
    GoRoute(
      path: '/order-detail/:id',
      name: 'order_detail',
      pageBuilder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return _smoothSlidePage(state, OrderDetailScreen(orderId: id));
      },
    ),
  ],
  errorBuilder: (context, state) => Scaffold(
    body: Center(
      child: Text('ទំព័ររកមិនឃើញ: ${state.error}'),
    ),
  ),
);
