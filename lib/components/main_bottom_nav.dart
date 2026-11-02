import 'package:flutter/material.dart';

class MainBottomNav extends StatelessWidget {
  const MainBottomNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    const activeColor = Color.fromRGBO(165, 227, 255, 1);

    final items = <_NavItem>[
      const _NavItem(icon: Icons.home, label: 'Home', tabIndex: 0),
      const _NavItem(icon: Icons.calendar_today, label: 'Schedule', tabIndex: 1),
      const _NavItem(icon: Icons.insights, label: 'Analysis', tabIndex: 3),
      const _NavItem(icon: Icons.dashboard_outlined, label: 'Dashboard', tabIndex: 4),
      const _NavItem(icon: Icons.person_outline, label: 'Profile', tabIndex: 5),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(items.length, (index) {
            final item = items[index];
            final isActive = item.tabIndex == currentIndex;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(item.tabIndex),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeInOut,
                height: 36,
                padding: isActive
                    ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6)
                    : const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isActive ? activeColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.icon,
                      color: isActive ? Colors.black : Colors.grey.shade700,
                      size: 18,
                    ),
                    if (isActive) ...[
                      const SizedBox(width: 5),
                      Text(
                        item.label,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({required this.icon, required this.label, required this.tabIndex});

  final IconData icon;
  final String label;
  final int tabIndex;
}



// number of dressing per day ( aka daily routine aka progress )