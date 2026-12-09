import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/wishlist/presentation/providers/wishlist_provider.dart';

class MainShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  static const Color _borderColor = Color(0xFFECEEF2);

  void _onItemTapped(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = navigationShell.currentIndex;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: const Border(
            top: BorderSide(color: _borderColor, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: [
                Expanded(
                  child: _NavBarItem(
                    index: 0,
                    selectedIndex: selectedIndex,
                    label: 'ទំព័រដើម',
                    activeIcon: Icons.home_rounded,
                    inactiveIcon: Icons.home_outlined,
                    onTap: () => _onItemTapped(0),
                  ),
                ),
                Expanded(
                  child: _NavBarItem(
                    index: 1,
                    selectedIndex: selectedIndex,
                    label: 'មុខម្ហូប',
                    activeIcon: Icons.restaurant_menu_rounded,
                    inactiveIcon: Icons.restaurant_menu_outlined,
                    onTap: () => _onItemTapped(1),
                  ),
                ),
                // Wishlist (ចូលចិត្ត) - isolated Consumer so badge updates don't rebuild all tabs
                Expanded(
                  child: Consumer(
                    builder: (context, ref, _) {
                      final wishlistCount = ref.watch(
                        wishlistProvider.select((list) => list.length),
                      );
                      return _NavBarItem(
                        index: 2,
                        selectedIndex: selectedIndex,
                        label: 'ចូលចិត្ត',
                        activeIcon: Icons.favorite_rounded,
                        inactiveIcon: Icons.favorite_outline_rounded,
                        badgeCount: wishlistCount,
                        badgeColor: const Color(0xFFEF4444),
                        onTap: () => _onItemTapped(2),
                      );
                    },
                  ),
                ),
                Expanded(
                  child: _NavBarItem(
                    index: 3,
                    selectedIndex: selectedIndex,
                    label: 'គណនី',
                    activeIcon: Icons.person_rounded,
                    inactiveIcon: Icons.person_outline_rounded,
                    onTap: () => _onItemTapped(3),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavBarItem extends StatefulWidget {
  final int index;
  final int selectedIndex;
  final String label;
  final IconData activeIcon;
  final IconData inactiveIcon;
  final int badgeCount;
  final Color badgeColor;
  final VoidCallback onTap;

  const _NavBarItem({
    required this.index,
    required this.selectedIndex,
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
    this.badgeCount = 0,
    this.badgeColor = const Color(0xFFF95620),
    required this.onTap,
  });

  @override
  State<_NavBarItem> createState() => _NavBarItemState();
}

class _NavBarItemState extends State<_NavBarItem> {
  static const Color _activeOrange = Color(0xFFF95620);
  static const Color _inactiveGrey = Color(0xFF9CA3AF);

  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final bool isSelected = widget.index == widget.selectedIndex;
    final Color iconColor = isSelected ? _activeOrange : _inactiveGrey;
    final Color labelColor = isSelected ? _activeOrange : _inactiveGrey;
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: () {
        setState(() => _isPressed = false);
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _isPressed ? 0.90 : 1.0,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // Color strictly on icon itself (zero background fill)
                  AnimatedScale(
                    scale: isSelected ? 1.1 : 1.0,
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      isSelected ? widget.activeIcon : widget.inactiveIcon,
                      color: iconColor,
                      size: 23,
                    ),
                  ),

                  // Wishlist Badge Counter
                  if (widget.badgeCount > 0)
                    Positioned(
                      top: -4,
                      right: -9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        decoration: BoxDecoration(
                          color: widget.badgeColor,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Center(
                          child: Text(
                            widget.badgeCount > 99 ? '99+' : '${widget.badgeCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontFamily: 'Kantumruy Pro',
                  fontSize: 10.5,
                  height: 1.25,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: labelColor,
                  letterSpacing: -0.2,
                ),
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
