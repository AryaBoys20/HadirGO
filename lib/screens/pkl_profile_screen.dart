import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/absensi_config.dart';
import '../models/attendance_model.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/logout_dialog.dart';
import 'pengajuan_screen.dart';
import '../widgets/ui_kit.dart';

/// Profil peserta PKL: identitas, statistik kehadiran, dan tombol keluar.
class PklProfileScreen extends StatefulWidget {
  final VoidCallback onOpenRiwayat;
  const PklProfileScreen({super.key, required this.onOpenRiwayat});

  @override
  State<PklProfileScreen> createState() => _PklProfileScreenState();
}

class _PklProfileScreenState extends State<PklProfileScreen> {
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _userStream =
      _uid.isEmpty
          ? const Stream.empty()
          : FirebaseFirestore.instance.collection('users').doc(_uid).snapshots();
  late final Stream<List<AttendanceModel>> _riwayatStream =
      FirestoreService().streamRiwayat();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _userStream,
        builder: (context, snap) {
          final d = snap.data?.data() ?? {};
          final nama = (d['nama'] ?? d['name'] ?? 'Peserta PKL').toString();
          final email =
              (d['email'] ?? FirebaseAuth.instance.currentUser?.email ?? '-')
                  .toString();
          final sekolah = (d['asalSekolah'] ?? '-').toString();
          final jurusan = (d['jurusan'] ?? '').toString();
          final foto = d['photoUrl'];
          final photo = (foto is String && foto.isNotEmpty) ? foto : null;
          final created = d['createdAt'];
          final bergabung = created is Timestamp
              ? Wib.tanggalPanjang(Wib.from(created.toDate()))
              : null;

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              _ProfileHeader(
                nama: nama,
                sekolah: sekolah,
                photo: photo,
                riwayat: _riwayatStream,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'Informasi Akun'),
                    const SizedBox(height: 12),
                    _InfoRow(
                        icon: Icons.mail_outline_rounded,
                        label: 'Email',
                        value: email),
                    _InfoRow(
                        icon: Icons.school_outlined,
                        label: 'Asal Sekolah',
                        value: sekolah),
                    if (jurusan.isNotEmpty)
                      _InfoRow(
                          icon: Icons.workspace_premium_outlined,
                          label: 'Jurusan',
                          value: jurusan),
                    if (bergabung != null)
                      _InfoRow(
                          icon: Icons.event_note_outlined,
                          label: 'Terdaftar sejak',
                          value: bergabung),
                    const SizedBox(height: 10),
                    _ActionRow(
                      icon: Icons.history_rounded,
                      title: 'Riwayat Absensi',
                      subtitle: 'Lihat seluruh catatan kehadiran',
                      onTap: widget.onOpenRiwayat,
                    ),
                    const SizedBox(height: 10),
                    _ActionRow(
                      icon: Icons.event_note_rounded,
                      title: 'Izin, Sakit & Telat',
                      subtitle: 'Ajukan dan pantau pengajuan',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PengajuanScreen()),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () => showLogoutFlow(context),
                        icon: const Icon(Icons.logout_rounded, size: 19),
                        label: const Text('Keluar dari akun',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.redAccent,
                          side: const BorderSide(color: AppColors.redAccent),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String nama;
  final String sekolah;
  final String? photo;
  final Stream<List<AttendanceModel>> riwayat;

  const _ProfileHeader({
    required this.nama,
    required this.sekolah,
    required this.photo,
    required this.riwayat,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.gradientPrimary,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: AppShadow.lifted,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: Colors.white.withValues(alpha: .35), width: 2),
                ),
                child: InitialsAvatar(
                  name: nama,
                  photoUrl: photo,
                  size: 82,
                  background: Colors.white.withValues(alpha: .2),
                  foreground: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text(nama,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.3)),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('PESERTA PKL',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w800)),
              ),
              if (sekolah.isNotEmpty && sekolah != '-') ...[
                const SizedBox(height: 8),
                Text(sekolah,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
              const SizedBox(height: 18),
              StreamBuilder<List<AttendanceModel>>(
                stream: riwayat,
                builder: (context, snap) {
                  final days = <DateTime, DateTime>{};
                  for (final a in snap.data ?? const <AttendanceModel>[]) {
                    final w = Wib.from(a.timestamp);
                    final dd = Wib.dateOnly(w);
                    final cur = days[dd];
                    if (cur == null || w.isBefore(cur)) days[dd] = w;
                  }
                  final total = days.length;
                  final telat = days.values.where(Wib.isLate).length;
                  final tepat = total - telat;
                  final pct = total == 0 ? 0 : (tepat / total * 100).round();
                  return Row(
                    children: [
                      Expanded(child: _Stat(value: '$total', label: 'Total hadir')),
                      const SizedBox(width: 9),
                      Expanded(child: _Stat(value: '$tepat', label: 'Tepat waktu')),
                      const SizedBox(width: 9),
                      Expanded(child: _Stat(value: '$pct%', label: 'Ketepatan')),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: .15)),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    height: 1.1,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            Text(label,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: Ui.card(context, radius: 16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: Ui.accentBg(context),
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: Ui.accent(context), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(fontSize: 10.5, color: Ui.muted(context))),
                  const SizedBox(height: 3),
                  Text(value,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Ui.text(context))),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: Ui.card(context, radius: 16),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: AppColors.primaryGreen,
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Ui.text(context))),
                      Text(subtitle,
                          style: TextStyle(
                              fontSize: 10.5, color: Ui.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Ui.muted(context)),
              ],
            ),
          ),
        ),
      );
}
