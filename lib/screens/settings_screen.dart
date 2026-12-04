import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/absensi_config.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/logout_dialog.dart';
import '../widgets/ui_kit.dart';

/// Pengaturan untuk semua peran.
/// - Peserta PKL: tema, aturan sesi, info sekolah (hanya baca), tentang, keluar.
/// - Pembimbing/Admin: sama, tetapi info sekolah bisa diubah.
class SettingsScreen extends StatefulWidget {
  /// true = pembimbing/admin, false = peserta, null = deteksi dari akun.
  final bool? staff;
  const SettingsScreen({super.key, this.staff});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _namaSekolah = TextEditingController();
  final _alamat = TextEditingController();
  final _tahunAjaran = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _isStaff = false;
  String _nama = '';
  String _email = '';
  String _jabatan = '';

  @override
  void initState() {
    super.initState();
    _isStaff = widget.staff ?? false;
    _ambilData();
  }

  @override
  void dispose() {
    _namaSekolah.dispose();
    _alamat.dispose();
    _tahunAjaran.dispose();
    super.dispose();
  }

  Future<void> _ambilData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final db = FirebaseFirestore.instance;

      if (user != null) {
        final me = await db.collection('users').doc(user.uid).get();
        final m = me.data() ?? {};
        _nama = (m['nama'] ?? m['name'] ?? '').toString();
        _email = (m['email'] ?? user.email ?? '').toString();
        _jabatan = (m['jabatan'] ?? '').toString();
        if (widget.staff == null) {
          _isStaff = (m['role'] ?? 'pkl').toString().toLowerCase() != 'pkl';
        }
      }

      final doc = await db.collection('settings').doc('sekolah').get();
      if (doc.exists) {
        final data = doc.data() ?? {};
        _namaSekolah.text = (data['namaSekolah'] ?? '').toString();
        _alamat.text = (data['alamat'] ?? '').toString();
        _tahunAjaran.text = (data['tahunAjaran'] ?? '').toString();
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'Periksa koneksi internet Anda.',
            title: 'Gagal Memuat');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _simpanData() async {
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance
          .collection('settings')
          .doc('sekolah')
          .set({
        'namaSekolah': _namaSekolah.text.trim(),
        'alamat': _alamat.text.trim(),
        'tahunAjaran': _tahunAjaran.text.trim(),
      }, SetOptions(merge: true));
      if (!mounted) return;
      AppSnackbar.success(context, 'Informasi sekolah berhasil diperbarui.',
          title: 'Berhasil Disimpan');
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'Pengaturan belum dapat disimpan.',
            title: 'Gagal Menyimpan');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        icon: const Icon(Icons.help_outline_rounded,
            color: AppColors.primaryGreen, size: 30),
        title: const Text('Bantuan'),
        content: Text(
          _isStaff
              ? 'Buka menu QR di tengah untuk menampilkan kode absensi. '
                  'Peserta memindai kode tersebut dari aplikasi mereka. '
                  'Gunakan menu Laporan untuk melihat dan membagikan rekap harian.'
              : 'Ketuk tombol Scan di tengah menu, lalu arahkan kamera ke QR '
                  'yang ditampilkan pembimbing. Absensi hanya dapat dilakukan '
                  'satu kali per hari. Jika ada kendala, hubungi pembimbing.',
          style: const TextStyle(height: 1.5),
        ),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Mengerti')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Ui.text(context);
    final muted = Ui.muted(context);
    final sesi = '${_hhmm(AbsensiConfig.sesiMulai)} - ${_hhmm(AbsensiConfig.sesiSelesai)} WIB';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          _Header(isStaff: _isStaff),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              children: [
                _AccountCard(
                    nama: _nama,
                    email: _email,
                    isStaff: _isStaff,
                    jabatan: _jabatan),
                const SizedBox(height: 22),
                const SectionHeader(
                    title: 'Tampilan', subtitle: 'Personalisasi aplikasi'),
                const SizedBox(height: 10),
                _Group(children: [
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: AppThemeController.mode,
                    builder: (context, mode, _) {
                      final dark = mode == ThemeMode.dark;
                      return SwitchListTile(
                        value: dark,
                        onChanged: AppThemeController.setDarkMode,
                        secondary: _IconBox(
                            icon: dark
                                ? Icons.dark_mode_rounded
                                : Icons.light_mode_rounded),
                        title: Text('Mode Gelap',
                            style: TextStyle(
                                color: text,
                                fontWeight: FontWeight.w800,
                                fontSize: 13)),
                        subtitle: Text(
                            dark
                                ? 'Tampilan gelap sedang aktif'
                                : 'Tampilan terang sedang aktif',
                            style: TextStyle(color: muted, fontSize: 11)),
                        activeThumbColor: AppColors.primaryGreen,
                      );
                    },
                  ),
                ]),
                const SizedBox(height: 22),
                const SectionHeader(
                    title: 'Aturan Absensi',
                    subtitle: 'Berlaku untuk seluruh peserta'),
                const SizedBox(height: 10),
                _Group(children: [
                  _Row(
                      icon: Icons.wb_sunny_outlined,
                      title: 'Sesi pagi',
                      subtitle: 'Waktu scan QR dibuka',
                      trailing: sesi),
                  _Row(
                      icon: Icons.timer_outlined,
                      title: 'Batas tepat waktu',
                      subtitle: 'Setelah ini dihitung terlambat',
                      trailing: '${_hhmm(AbsensiConfig.batasTepatWaktu)} WIB'),
                  const _Row(
                      icon: Icons.public_rounded,
                      title: 'Zona waktu',
                      subtitle: 'Semua jam memakai waktu Indonesia Barat',
                      trailing: 'WIB'),
                ]),
                const SizedBox(height: 22),
                SectionHeader(
                  title: 'Informasi Sekolah',
                  subtitle: _isStaff
                      ? 'Dapat diubah oleh pembimbing'
                      : 'Informasi yang digunakan aplikasi',
                ),
                const SizedBox(height: 10),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(
                        child: CircularProgressIndicator(
                            color: AppColors.primaryGreen)),
                  )
                else if (_isStaff)
                  _schoolForm()
                else
                  _schoolReadOnly(),
                const SizedBox(height: 22),
                const SectionHeader(
                    title: 'Tentang & Bantuan',
                    subtitle: 'Informasi aplikasi'),
                const SizedBox(height: 10),
                _Group(children: [
                  const _Row(
                      icon: Icons.fingerprint_rounded,
                      title: 'HadirGo',
                      subtitle: 'Portal Absensi Peserta PKL',
                      trailing: 'v1.0.0'),
                  _Row(
                      icon: Icons.help_outline_rounded,
                      title: 'Bantuan',
                      subtitle: 'Cara memakai aplikasi',
                      onTap: _showHelp),
                  const _Row(
                      icon: Icons.verified_user_outlined,
                      title: 'Privasi & keamanan',
                      subtitle: 'Data akun dikelola melalui sistem HadirGo'),
                ]),
                const SizedBox(height: 22),
                SizedBox(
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
                const SizedBox(height: 14),
                Center(
                  child: Text('HadirGo · Smart Attendance Management',
                      style: TextStyle(color: muted, fontSize: 10)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _hhmm(Duration d) =>
      '${d.inHours.toString().padLeft(2, '0')}:${(d.inMinutes % 60).toString().padLeft(2, '0')}';

  Widget _schoolForm() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Ui.card(context, radius: 19),
      child: Column(children: [
        _SchoolField(
            controller: _namaSekolah,
            label: 'Nama Sekolah',
            icon: Icons.school_outlined),
        const SizedBox(height: 12),
        _SchoolField(
            controller: _alamat,
            label: 'Alamat Sekolah',
            icon: Icons.location_on_outlined,
            maxLines: 2),
        const SizedBox(height: 12),
        _SchoolField(
            controller: _tahunAjaran,
            label: 'Tahun Ajaran',
            icon: Icons.calendar_month_outlined),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            onPressed: _saving ? null : _simpanData,
            icon: _saving
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save_rounded, size: 18),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan Perubahan'),
          ),
        ),
      ]),
    );
  }

  Widget _schoolReadOnly() {
    final items = <Widget>[
      if (_namaSekolah.text.isNotEmpty)
        _Row(
            icon: Icons.school_outlined,
            title: 'Nama Sekolah',
            subtitle: _namaSekolah.text),
      if (_alamat.text.isNotEmpty)
        _Row(
            icon: Icons.location_on_outlined,
            title: 'Alamat',
            subtitle: _alamat.text),
      if (_tahunAjaran.text.isNotEmpty)
        _Row(
            icon: Icons.calendar_month_outlined,
            title: 'Tahun Ajaran',
            subtitle: _tahunAjaran.text),
    ];
    if (items.isEmpty) {
      return const StateCard(
        icon: Icons.school_outlined,
        title: 'Belum ada informasi',
        message: 'Pembimbing belum mengisi informasi sekolah.',
      );
    }
    return _Group(children: items);
  }
}

// ===================== KOMPONEN =====================

class _Header extends StatelessWidget {
  final bool isStaff;
  const _Header({required this.isStaff});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: isStaff
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.ink, AppColors.forestGreen],
              )
            : AppColors.gradientPrimary,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: AppShadow.lifted,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Row(
            children: [
              if (Navigator.of(context).canPop())
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(12),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.arrow_back_rounded, color: Colors.white),
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Pengaturan',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.3)),
                    const SizedBox(height: 2),
                    Text(
                        isStaff
                            ? 'Kelola tampilan dan informasi sekolah'
                            : 'Atur pengalaman HadirGo kamu',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child:
                    const Icon(Icons.tune_rounded, color: Colors.white, size: 23),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final String nama;
  final String email;
  final bool isStaff;
  final String jabatan;
  const _AccountCard({
    required this.nama,
    required this.email,
    required this.isStaff,
    required this.jabatan,
  });

  @override
  Widget build(BuildContext context) {
    final label = isStaff
        ? (jabatan.isNotEmpty ? jabatan : 'PEMBIMBING')
        : 'PESERTA PKL';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: Ui.card(context, radius: 20),
      child: Row(
        children: [
          InitialsAvatar(name: nama.isEmpty ? 'HadirGo' : nama, size: 52),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nama.isEmpty ? 'Akun HadirGo' : nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Ui.text(context))),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: Ui.muted(context))),
                ],
                const SizedBox(height: 6),
                StatusPill(
                    label: label.toUpperCase(), color: AppColors.primaryGreen),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(height: 1, indent: 68, color: Ui.line(context)));
      }
      rows.add(children[i]);
    }
    return Container(
      decoration: Ui.card(context, radius: 19),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailing;
  final VoidCallback? onTap;
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: _IconBox(icon: icon),
      title: Text(title,
          style: TextStyle(
              color: Ui.text(context),
              fontWeight: FontWeight.w800,
              fontSize: 13)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!,
              style: TextStyle(color: Ui.muted(context), fontSize: 11)),
      trailing: trailing != null
          ? Text(trailing!,
              style: TextStyle(
                  color: Ui.accent(context),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800))
          : (onTap != null
              ? Icon(Icons.chevron_right_rounded, color: Ui.muted(context))
              : null),
    );
  }
}

class _IconBox extends StatelessWidget {
  final IconData icon;
  const _IconBox({required this.icon});

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
            color: AppColors.primaryGreen.withValues(alpha: .11),
            borderRadius: BorderRadius.circular(13)),
        child: Icon(icon, color: Ui.accent(context), size: 20),
      );
}

class _SchoolField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final int maxLines;
  const _SchoolField({
    required this.controller,
    required this.label,
    required this.icon,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 19),
        ),
      );
}
