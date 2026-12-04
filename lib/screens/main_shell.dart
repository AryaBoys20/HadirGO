import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/hadir_bottom_nav.dart';
import 'dashboard_pembimbing.dart';
import 'data_pkl_screen.dart';
import 'generate_qr_screen.dart';
import 'laporan_screen.dart';
import 'settings_screen.dart';

/// Shell untuk admin/pembimbing: Dashboard, Peserta, QR (tengah), Laporan,
/// Pengaturan. Tombol QR membuka layar buat QR absensi.
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = ShellTab.dashboard;

  // Urutan item nav (4 item) -> indeks tab pada IndexedStack.
  static const _navToTab = [
    ShellTab.dashboard,
    ShellTab.peserta,
    ShellTab.laporan,
    ShellTab.pengaturan,
  ];

  void _select(int tab) {
    if (tab == 2) {
      _openQr();
      return;
    }
    setState(() => _tab = tab);
  }

  void _openQr() {
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const GenerateQrScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardPembimbing(onSelectTab: _select),
      const DataPklScreen(),
      const SizedBox.shrink(), // slot tombol QR (tidak ditampilkan)
      const LaporanScreen(),
      const SettingsScreen(staff: true),
    ];

    return PopScope(
      canPop: _tab == ShellTab.dashboard,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = ShellTab.dashboard);
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: IndexedStack(index: _tab, children: pages),
        bottomNavigationBar: HadirBottomNav(
          selectedIndex: _navToTab.indexOf(_tab),
          onSelect: (i) => _select(_navToTab[i]),
          centerIcon: Icons.qr_code_2_rounded,
          centerLabel: 'QR',
          onCenter: _openQr,
          // Pembimbing: gradien gelap dengan cincin emas supaya beda dari user.
          centerGradient: const [AppColors.ink, AppColors.forestGreen],
          centerRing: AppColors.goldAccent,
          items: const [
            HadirNavItem(Icons.space_dashboard_outlined,
                Icons.space_dashboard_rounded, 'Dashboard'),
            HadirNavItem(
                Icons.people_outline_rounded, Icons.people_rounded, 'Peserta'),
            HadirNavItem(Icons.insert_chart_outlined_rounded,
                Icons.insert_chart_rounded, 'Laporan'),
            HadirNavItem(
                Icons.settings_outlined, Icons.settings_rounded, 'Pengaturan'),
          ],
        ),
      ),
    );
  }
}
