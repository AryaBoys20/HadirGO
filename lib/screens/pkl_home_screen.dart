import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/hadir_bottom_nav.dart';
import 'history_screen.dart';
import 'pkl_beranda_screen.dart';
import 'pkl_profile_screen.dart';
import 'scan_screen.dart';
import 'settings_screen.dart';

/// Shell untuk peserta PKL: Beranda, Riwayat, Scan (tombol tengah),
/// Profil, Pengaturan.
class PklHomeScreen extends StatefulWidget {
  const PklHomeScreen({super.key});

  @override
  State<PklHomeScreen> createState() => _PklHomeScreenState();
}

class _PklHomeScreenState extends State<PklHomeScreen> {
  static const _tabBeranda = 0;
  static const _tabRiwayat = 1;

  int _tab = _tabBeranda;

  void _select(int i) => setState(() => _tab = i);

  void _openScan() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScanScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      PklBerandaScreen(
        onScan: _openScan,
        onOpenRiwayat: () => _select(_tabRiwayat),
      ),
      const HistoryScreen(),
      PklProfileScreen(onOpenRiwayat: () => _select(_tabRiwayat)),
      const SettingsScreen(staff: false),
    ];

    return PopScope(
      // Tombol back di tab selain Beranda kembali ke Beranda dulu.
      canPop: _tab == _tabBeranda,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(_tabBeranda);
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: IndexedStack(index: _tab, children: pages),
        bottomNavigationBar: HadirBottomNav(
          selectedIndex: _tab,
          onSelect: _select,
          centerIcon: Icons.qr_code_scanner_rounded,
          centerLabel: 'Scan',
          onCenter: _openScan,
          centerGradient: const [AppColors.forestGreen, AppColors.primaryGreen],
          items: const [
            HadirNavItem(
                Icons.home_outlined, Icons.home_rounded, 'Beranda'),
            HadirNavItem(
                Icons.history_rounded, Icons.history_rounded, 'Riwayat'),
            HadirNavItem(
                Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
            HadirNavItem(
                Icons.settings_outlined, Icons.settings_rounded, 'Pengaturan'),
          ],
        ),
      ),
    );
  }
}
