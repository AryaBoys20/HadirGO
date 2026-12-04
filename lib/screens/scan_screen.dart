import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';

/// Layar scan QR absensi untuk peserta PKL.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _line = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  bool _isProcessing = false;

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  Future<void> _onScan(BarcodeCapture capture) async {
    if (_isProcessing) return;
    if (capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;

    setState(() => _isProcessing = true);
    final sessionId = raw.trim();

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        throw Exception('Sesi login tidak ditemukan. Silakan masuk kembali.');
      }
      final userDoc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final namaPkl = (userDoc.data()?['nama'] ?? 'Anak PKL').toString();

      await FirestoreService().simpanAbsensi(sessionId, namaPkl);

      if (!mounted) return;
      AppSnackbar.success(context, 'Kehadiran Anda sudah tercatat di sistem.',
          title: 'Absensi Berhasil');
      await Future.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, e.toString().replaceAll('Exception: ', ''),
          title: 'Absensi Gagal');
      // Jeda sebelum boleh memindai lagi, supaya QR yang sama tidak memicu
      // pesan error berulang-ulang.
      await Future.delayed(const Duration(milliseconds: 2500));
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth.isFinite ? c.maxWidth : 360.0;
        final h = c.maxHeight.isFinite ? c.maxHeight : 640.0;
        final frame = (w < h ? w : h) * 0.62 > 270.0
            ? 270.0
            : (w < h ? w : h) * 0.62;
        final frameRect = Rect.fromCenter(
          center: Offset(w / 2, h * 0.42),
          width: frame,
          height: frame,
        );
        return SizedBox(
          width: w,
          height: h,
          child: Stack(
        children: [
          Positioned.fill(
            child: MobileScanner(fit: BoxFit.cover, onDetect: _onScan),
          ),
          // Lapisan gelap dengan lubang di area scan.
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _OverlayPainter(frameRect)),
            ),
          ),
          // Garis pemindai bergerak.
          AnimatedBuilder(
            animation: _line,
            builder: (_, __) => Positioned(
              left: frameRect.left + 18,
              width: frame - 36,
              top: frameRect.top + 14 + (frame - 28) * _line.value,
              child: IgnorePointer(
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: LinearGradient(colors: [
                      AppColors.mintGreen.withValues(alpha: 0),
                      AppColors.mintGreen,
                      AppColors.mintGreen.withValues(alpha: 0),
                    ]),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.mintGreen.withValues(alpha: .6),
                          blurRadius: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Bar atas.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  _RoundButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Scan QR Absensi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
          ),
          // Petunjuk bawah.
          Positioned(
            left: 24,
            right: 24,
            bottom: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .55),
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: .12)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primaryGreen,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: _isProcessing
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.5, color: Colors.white),
                              )
                            : const Icon(Icons.qr_code_2_rounded,
                                color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isProcessing
                                  ? 'Memproses absensi...'
                                  : 'Arahkan ke QR pembimbing',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Posisikan QR di dalam kotak sampai terbaca otomatis.',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  height: 1.35),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
        );
      }),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.black.withValues(alpha: .45),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: Colors.white, size: 22),
          ),
        ),
      );
}

class _OverlayPainter extends CustomPainter {
  final Rect frame;
  _OverlayPainter(this.frame);

  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(frame, const Radius.circular(26));
    final overlay = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(hole),
    );
    canvas.drawPath(
        overlay, Paint()..color = Colors.black.withValues(alpha: .62));

    // Sudut-sudut kotak.
    final p = Paint()
      ..color = AppColors.mintGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const len = 34.0;
    const r = 26.0;
    final l = frame.left, t = frame.top, rr = frame.right, b = frame.bottom;

    canvas.drawPath(
        Path()
          ..moveTo(l, t + len)
          ..lineTo(l, t + r)
          ..arcToPoint(Offset(l + r, t), radius: const Radius.circular(r))
          ..lineTo(l + len, t),
        p);
    canvas.drawPath(
        Path()
          ..moveTo(rr - len, t)
          ..lineTo(rr - r, t)
          ..arcToPoint(Offset(rr, t + r), radius: const Radius.circular(r))
          ..lineTo(rr, t + len),
        p);
    canvas.drawPath(
        Path()
          ..moveTo(l, b - len)
          ..lineTo(l, b - r)
          ..arcToPoint(Offset(l + r, b),
              radius: const Radius.circular(r), clockwise: false)
          ..lineTo(l + len, b),
        p);
    canvas.drawPath(
        Path()
          ..moveTo(rr - len, b)
          ..lineTo(rr - r, b)
          ..arcToPoint(Offset(rr, b - r),
              radius: const Radius.circular(r), clockwise: false)
          ..lineTo(rr, b - len),
        p);
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter old) => old.frame != frame;
}
