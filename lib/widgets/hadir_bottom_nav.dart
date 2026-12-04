import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'ui_kit.dart';

class HadirNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const HadirNavItem(this.icon, this.activeIcon, this.label);
}

/// Bottom navigation dengan tombol aksi bulat di tengah (Scan / QR).
/// [items] harus berisi 4 item: 2 di kiri, 2 di kanan tombol tengah.
class HadirBottomNav extends StatelessWidget {
  final List<HadirNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final IconData centerIcon;
  final String centerLabel;
  final VoidCallback onCenter;
  final List<Color> centerGradient;
  final Color? centerRing;

  const HadirBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.centerIcon,
    required this.centerLabel,
    required this.onCenter,
    this.centerGradient = const [AppColors.forestGreen, AppColors.primaryGreen],
    this.centerRing,
  }) : assert(items.length == 4);

  static const double _barHeight = 66;
  static const double _overhang = 26;
  static const double _buttonSize = 64;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).padding.bottom;
    final dark = Ui.dark(context);
    final ring = centerRing ?? Ui.surface(context);

    return SizedBox(
      height: _barHeight + _overhang + inset,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _barHeight + inset,
            child: Container(
              padding: EdgeInsets.only(bottom: inset),
              decoration: BoxDecoration(
                color: Ui.surface(context),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(26)),
                border: Border(top: BorderSide(color: Ui.line(context))),
                boxShadow: dark
                    ? const []
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .07),
                          blurRadius: 24,
                          offset: const Offset(0, -6),
                        ),
                      ],
              ),
              child: Row(
                children: [
                  _NavButton(
                    item: items[0],
                    selected: selectedIndex == 0,
                    onTap: () => onSelect(0),
                  ),
                  _NavButton(
                    item: items[1],
                    selected: selectedIndex == 1,
                    onTap: () => onSelect(1),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          centerLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Ui.accent(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _NavButton(
                    item: items[2],
                    selected: selectedIndex == 2,
                    onTap: () => onSelect(2),
                  ),
                  _NavButton(
                    item: items[3],
                    selected: selectedIndex == 3,
                    onTap: () => onSelect(3),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: onCenter,
                child: Container(
                  width: _buttonSize,
                  height: _buttonSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: centerGradient,
                    ),
                    border: Border.all(color: ring, width: 5),
                    boxShadow: [
                      BoxShadow(
                        color: centerGradient.last.withValues(alpha: .38),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Icon(centerIcon, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final HadirNavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? Ui.accent(context) : Ui.muted(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 50,
              height: 30,
              decoration: BoxDecoration(
                color: selected ? Ui.accentBg(context) : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                selected ? item.activeIcon : item.icon,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
