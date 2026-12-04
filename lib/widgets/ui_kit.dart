import 'package:flutter/material.dart';

import '../models/absensi_config.dart';
import '../theme/app_theme.dart';

/// Helper warna & dekorasi yang otomatis mengikuti mode terang/gelap.
class Ui {
  Ui._();

  static bool dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
  static Color surface(BuildContext c) => Theme.of(c).colorScheme.surface;
  static Color text(BuildContext c) => Theme.of(c).colorScheme.onSurface;
  static Color muted(BuildContext c) =>
      dark(c) ? Colors.white60 : AppColors.secondaryText;
  static Color accent(BuildContext c) =>
      dark(c) ? const Color(0xFF83D99F) : AppColors.forestGreen;
  static Color accentBg(BuildContext c) =>
      dark(c) ? const Color(0xFF254A34) : AppColors.lightGreen;
  static Color line(BuildContext c) =>
      dark(c) ? Colors.white10 : const Color(0xFFE8EEE9);

  /// Warna latar lembut dari sebuah warna aksen.
  static Color tint(BuildContext c, Color base, [double alpha = .12]) =>
      base.withValues(alpha: dark(c) ? alpha + .06 : alpha);

  static BoxDecoration card(BuildContext c, {double radius = 20}) =>
      BoxDecoration(
        color: surface(c),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: line(c)),
        boxShadow: dark(c) ? const [] : AppShadow.soft,
      );

  static String initials(String name) {
    final parts = name
        .replaceAll(RegExp(r'^(Dr\.|Prof\.|Ir\.)\s*'), '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0]).join().toUpperCase();
  }

  static String bulanSingkat(int month) => Wib.bulan[month - 1].substring(0, 3);

  static String greeting(DateTime wib) {
    final h = wib.hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }
}

/// Judul bagian + aksi "Lihat Semua" opsional.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? badge;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: Ui.text(context),
                        ),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      badge!,
                    ],
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 11.5, color: Ui.muted(context)),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      actionLabel!,
                      style: TextStyle(
                        color: Ui.accent(context),
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        size: 18, color: Ui.accent(context)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Avatar bulat: foto bila ada, kalau tidak inisial nama.
class InitialsAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double size;
  final Color? background;
  final Color? foreground;

  const InitialsAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.size = 44,
    this.background,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final bg = background ?? Ui.accentBg(context);
    final fg = foreground ?? Ui.accent(context);
    final initials = Center(
      child: Text(
        Ui.initials(name),
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w900,
          fontSize: size * .36,
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
      child: ClipOval(
        child: (photoUrl != null && photoUrl!.isNotEmpty)
            ? Image.network(
                photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => initials,
              )
            : initials,
      ),
    );
  }
}

/// Label status kecil berbentuk pil.
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Ui.tint(context, color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              letterSpacing: .3,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu kosong / error dengan ikon, pesan, dan tombol opsional.
class StateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const StateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      decoration: Ui.card(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Ui.accentBg(context),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Ui.accent(context), size: 27),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Ui.text(context),
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: Ui.muted(context), fontSize: 11.5, height: 1.5),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryGreen,
                side: const BorderSide(color: AppColors.primaryGreen),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
