import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/absensi_config.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/ui_kit.dart';

/// Layar pembimbing untuk menampilkan QR absensi yang dipindai peserta.
class GenerateQrScreen extends StatefulWidget {
  const GenerateQrScreen({super.key});

  @override
  State<GenerateQrScreen> createState() => _GenerateQrScreenState();
}

class _GenerateQrScreenState extends State<GenerateQrScreen> {
  String? _sessionId;
  bool _loading = true;
  DateTime? _createdAt;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  Future<void> _generate() async {
    setState(() => _loading = true);
    try {
      final id = await FirestoreService().buatSesiQR();
      if (!mounted) return;
      setState(() {
        _sessionId = id;
        _createdAt = Wib.now();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      AppSnackbar.error(
          context, e.toString().replaceAll('Exception: ', ''),
          title: 'Gagal Membuat QR');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.ink, AppColors.forestGreen],
              ),
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(30)),
              boxShadow: AppShadow.lifted,
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 20, 22),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white),
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('QR Absensi',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900)),
                          SizedBox(height: 2),
                          Text('Tunjukkan ke peserta PKL untuk di-scan',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 12)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.goldAccent.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text('PEMBIMBING',
                          style: TextStyle(
                              color: AppColors.goldAccent,
                              fontSize: 9.5,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: _loading
                    ? const CircularProgressIndicator(
                        color: AppColors.primaryGreen)
                    : _sessionId == null
                        ? StateCard(
                            icon: Icons.qr_code_2_rounded,
                            title: 'Gagal membuat QR',
                            message: 'Periksa koneksi lalu coba lagi.',
                            actionLabel: 'Coba Lagi',
                            onAction: _generate,
                          )
                        : _qrBody(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _qrBody(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
                color: AppColors.goldAccent.withValues(alpha: .6), width: 2),
            boxShadow: AppShadow.cardLifted,
          ),
          child: QrImageView(data: _sessionId!, size: 250),
        ),
        const SizedBox(height: 22),
        Text('Sesi Absensi Aktif',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Ui.text(context))),
        const SizedBox(height: 6),
        Text(
            'Dibuat ${_createdAt == null ? '' : Wib.hhmm(_createdAt!)} WIB · ${AbsensiConfig.sesiLabel()}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Ui.muted(context))),
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: _generate,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Generate Ulang QR'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.forestGreen,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ],
    );
  }
}
