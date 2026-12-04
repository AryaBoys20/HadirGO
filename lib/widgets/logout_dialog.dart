import 'package:flutter/material.dart';

import '../screens/login_screen.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'app_snackbar.dart';

/// Dialog konfirmasi keluar, dipakai bersama oleh layar user & pembimbing.
Future<void> showLogoutFlow(BuildContext context) async {
  final confirm = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      icon: const Icon(Icons.logout_rounded,
          color: AppColors.redAccent, size: 30),
      title: const Text('Keluar dari akun?'),
      content: const Text('Anda perlu login kembali untuk menggunakan HadirGo.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.redAccent),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Ya, Keluar'),
        ),
      ],
    ),
  );
  if (confirm != true) return;
  await AuthService().logout();
  if (!context.mounted) return;
  AppSnackbar.info(context, 'Anda telah keluar dari akun HadirGo.',
      title: 'Berhasil Logout');
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
}
