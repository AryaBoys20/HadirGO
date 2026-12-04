import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Tampilan splash HadirGo (dipakai bersama oleh SplashScreen & LoadingScreen
/// agar transisi antar keduanya mulus).
class SplashView extends StatelessWidget {
  /// 0.0 – 1.0
  final double progress;
  final String statusText;

  const SplashView({
    super.key,
    required this.progress,
    this.statusText = 'Memuat...',
  });

  @override
  Widget build(BuildContext context) {
    final pct = (progress.clamp(0.0, 1.0) * 100).round();
    return Scaffold(
      backgroundColor: AppColors.forestGreen,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.15),
            radius: 1.0,
            colors: [Color(0xFF0B6B35), Color(0xFF004A22), Color(0xFF00210F)],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              const _Dot(top: 0.0, right: 0.66, size: 6, alignRight: true),
              const _Dot(top: 0.33, left: -3, size: 14),
              const _Dot(top: 0.66, right: 0.26, size: 10, alignRight: true),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _LogoBox(),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 9),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12)),
                        ),
                        child: const Text(
                          'Sistem Presensi PKL & Akademik',
                          style: TextStyle(
                            color: AppColors.mintGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'HadirGo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Smart Attendance Management',
                        style: TextStyle(
                          color: AppColors.mintGreen,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 32,
                right: 32,
                bottom: 18,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 5,
                        color: Colors.white.withValues(alpha: 0.12),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress.clamp(0.0, 1.0),
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [AppColors.mintGreen, Colors.white],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(statusText,
                            style: const TextStyle(
                                color: AppColors.mintGreen,
                                fontSize: 14,
                                fontWeight: FontWeight.w600)),
                        Text('$pct%',
                            style: const TextStyle(
                                color: AppColors.mintGreen,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1)),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'UNIVERSITAS JENDERAL ACHMAD YANI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Fakultas Sains dan Informatika — Kampus Cimahi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.mintGreen.withValues(alpha: 0.85),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoBox extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      height: 130,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: const Color(0xFF0E3F26),
              borderRadius: BorderRadius.circular(34),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16), width: 2.5),
            ),
            alignment: Alignment.center,
            child: Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0E8A45), Color(0xFF065F2E)],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(Icons.school_rounded,
                  color: Colors.white, size: 42),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.mintGreen,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF0E3F26), width: 2),
              ),
              child: const Icon(Icons.qr_code_scanner_rounded,
                  size: 20, color: AppColors.forestGreen),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final double top;
  final double? left;
  final double? right;
  final double size;
  final bool alignRight;
  const _Dot({
    required this.top,
    this.left,
    this.right,
    required this.size,
    this.alignRight = false,
  });

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context).size;
    return Positioned(
      top: mq.height * top,
      left: alignRight ? null : left,
      right: alignRight ? mq.width * (right ?? 0) : null,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.mintGreen,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
                color: AppColors.mintGreen.withValues(alpha: 0.5),
                blurRadius: 8),
          ],
        ),
      ),
    );
  }
}
