import 'package:flutter/material.dart';

import '../models/pengajuan_model.dart';
import '../services/pengajuan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/ui_kit.dart';
import 'pengajuan_screen.dart';

/// Menyetujui / menolak pengajuan, dengan catatan opsional.
Future<void> putuskanPengajuan(
    BuildContext context, PengajuanModel p, bool setuju) async {
  final ctrl = TextEditingController();
  final lanjut = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      icon: Icon(
        setuju ? Icons.check_circle_rounded : Icons.cancel_rounded,
        color: setuju ? AppColors.primaryGreen : AppColors.redAccent,
        size: 32,
      ),
      title: Text(setuju ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              '${p.namaPkl} · ${p.jenisLabel} · ${tanggalLabel(p.tanggal)}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Catatan untuk peserta (opsional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal')),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor:
                  setuju ? AppColors.primaryGreen : AppColors.redAccent),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(setuju ? 'Setujui' : 'Tolak'),
        ),
      ],
    ),
  );
  final catatan = ctrl.text;
  ctrl.dispose();
  if (lanjut != true) return;
  try {
    await PengajuanService().putuskan(p.id, setuju: setuju, catatan: catatan);
    if (context.mounted) {
      AppSnackbar.success(
          context, setuju ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.',
          title: 'Berhasil');
    }
  } catch (e) {
    if (context.mounted) {
      AppSnackbar.error(context, 'Keputusan belum bisa disimpan.',
          title: 'Gagal');
    }
  }
}

/// Layar pembimbing: kelola semua pengajuan peserta.
class PengajuanAdminScreen extends StatefulWidget {
  const PengajuanAdminScreen({super.key});

  @override
  State<PengajuanAdminScreen> createState() => _PengajuanAdminScreenState();
}

class _PengajuanAdminScreenState extends State<PengajuanAdminScreen> {
  late final Stream<List<PengajuanModel>> _stream =
      PengajuanService().streamSemua();
  String _filter = PengajuanModel.menungguStatus;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StreamBuilder<List<PengajuanModel>>(
        stream: _stream,
        builder: (context, snap) {
          final all = snap.data ?? const <PengajuanModel>[];
          int n(String s) => all.where((p) => p.status == s).length;
          final list = _filter == 'semua'
              ? all
              : all.where((p) => p.status == _filter).toList();

          return Column(
            children: [
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.ink, AppColors.forestGreen],
                  ),
                  borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(30)),
                  boxShadow: AppShadow.lifted,
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 20, 20),
                    child: Row(children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white),
                      ),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Pengajuan Peserta',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900)),
                            SizedBox(height: 2),
                            Text('Izin, sakit, dan pemberitahuan telat',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                      StatusPill(
                          label: '${n(PengajuanModel.menungguStatus)} MENUNGGU',
                          color: AppColors.goldAccent),
                    ]),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        _Chip(
                            label: 'Menunggu (${n(PengajuanModel.menungguStatus)})',
                            selected: _filter == PengajuanModel.menungguStatus,
                            onTap: () => setState(
                                () => _filter = PengajuanModel.menungguStatus)),
                        _Chip(
                            label: 'Disetujui (${n(PengajuanModel.disetujuiStatus)})',
                            selected: _filter == PengajuanModel.disetujuiStatus,
                            onTap: () => setState(
                                () => _filter = PengajuanModel.disetujuiStatus)),
                        _Chip(
                            label: 'Ditolak (${n(PengajuanModel.ditolakStatus)})',
                            selected: _filter == PengajuanModel.ditolakStatus,
                            onTap: () => setState(
                                () => _filter = PengajuanModel.ditolakStatus)),
                        _Chip(
                            label: 'Semua (${all.length})',
                            selected: _filter == 'semua',
                            onTap: () => setState(() => _filter = 'semua')),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    if (snap.hasError)
                      StateCard(
                        icon: Icons.lock_outline_rounded,
                        title: 'Pengajuan belum bisa dimuat',
                        message:
                            'Pastikan aturan Firestore untuk koleksi "pengajuan" sudah dipasang.\n${snap.error}',
                      )
                    else if (snap.connectionState == ConnectionState.waiting &&
                        !snap.hasData)
                      const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(
                            child: CircularProgressIndicator(
                                color: AppColors.primaryGreen)),
                      )
                    else if (list.isEmpty)
                      const StateCard(
                        icon: Icons.inbox_outlined,
                        title: 'Tidak ada pengajuan',
                        message: 'Belum ada data untuk filter ini.',
                      )
                    else
                      for (final p in list) _AdminTile(p: p),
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

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: selected ? AppColors.primaryGreen : Ui.surface(context),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: selected ? AppColors.primaryGreen : Ui.line(context)),
              ),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : Ui.muted(context))),
            ),
          ),
        ),
      );
}

class _AdminTile extends StatelessWidget {
  final PengajuanModel p;
  const _AdminTile({required this.p});

  @override
  Widget build(BuildContext context) {
    final c = jenisColor(p.jenis);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: Ui.card(context, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            InitialsAvatar(name: p.namaPkl, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.namaPkl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Ui.text(context))),
                  const SizedBox(height: 2),
                  Text(tanggalLabel(p.tanggal),
                      style: TextStyle(fontSize: 11, color: Ui.muted(context))),
                ],
              ),
            ),
            StatusPill(
                label: p.jenisLabel.toUpperCase(),
                color: c,
                icon: jenisIcon(p.jenis)),
          ]),
          if (p.jenis == PengajuanModel.telat && p.jam.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Perkiraan tiba ±${p.jam} WIB',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w800, color: c)),
          ],
          const SizedBox(height: 8),
          Text(p.alasan,
              style: TextStyle(
                  fontSize: 12.5, height: 1.45, color: Ui.text(context))),
          const SizedBox(height: 10),
          if (p.menunggu)
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => putuskanPengajuan(context, p, false),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Tolak'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.redAccent,
                    side: const BorderSide(color: AppColors.redAccent),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => putuskanPengajuan(context, p, true),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Setujui'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ])
          else
            Row(children: [
              StatusPill(label: p.statusLabel, color: statusColor(p)),
              if (p.catatan.isNotEmpty) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Catatan: ${p.catatan}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Ui.muted(context))),
                ),
              ],
            ]),
        ],
      ),
    );
  }
}
