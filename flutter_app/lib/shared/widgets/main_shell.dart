import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../features/wishlist/presentation/providers/wishlist_provider.dart';

class MainShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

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
          border: const Border(
            top: BorderSide(color: AppTheme.borderColor, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 14,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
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
                        badgeColor: Colors.red.shade600,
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
    this.badgeColor = AppTheme.primaryColor,
    required this.onTap,
  });

  @override
  State<_NavBarItem> createState() => _NavBarItemState();
}

class _NavBarItemState extends State<_NavBarItem> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final bool isSelected = widget.index == widget.selectedIndex;
    final Color iconColor = isSelected ? AppTheme.primaryColor : const Color(0xFF94A3B8);
    final Color textColor = isSelected ? AppTheme.primaryColor : const Color(0xFF94A3B8);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // Smooth Animated Pill + Icon
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: isSelected ? AppTheme.primarySubtle : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      isSelected ? widget.activeIcon : widget.inactiveIcon,
                      color: iconColor,
                      size: 22,
                    ),
                  ),

                  // Badge Counter for Favorites
                  if (widget.badgeCount > 0)
                    Positioned(
                      top: -2,
                      right: 2,
                      child: AnimatedScale(
                        scale: widget.badgeCount > 0 ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutBack,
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
                    ),
                ],
              ),
              const SizedBox(height: 3),

              // Animated Text Label
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontFamily: 'Kantumruy Pro',
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: textColor,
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
