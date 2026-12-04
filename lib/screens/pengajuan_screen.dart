import 'package:flutter/material.dart';

import '../models/absensi_config.dart';
import '../models/pengajuan_model.dart';
import '../services/pengajuan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/ui_kit.dart';

Color jenisColor(String jenis) {
  switch (jenis) {
    case PengajuanModel.sakit:
      return AppColors.purpleAccent;
    case PengajuanModel.telat:
      return const Color(0xFFB8860B);
    default:
      return AppColors.blueAccent;
  }
}

IconData jenisIcon(String jenis) {
  switch (jenis) {
    case PengajuanModel.sakit:
      return Icons.medical_services_rounded;
    case PengajuanModel.telat:
      return Icons.schedule_rounded;
    default:
      return Icons.event_note_rounded;
  }
}

Color statusColor(PengajuanModel p) => p.disetujui
    ? AppColors.primaryGreen
    : (p.ditolak ? AppColors.redAccent : const Color(0xFFB8860B));

String tanggalLabel(String key) {
  final p = PengajuanModel(
    id: '',
    uidPkl: '',
    namaPkl: '',
    jenis: '',
    tanggal: key,
    jam: '',
    alasan: '',
    status: '',
    catatan: '',
    createdAt: DateTime.now(),
  );
  return Wib.tanggalPanjang(p.tanggalDate);
}

/// Layar peserta: daftar pengajuan sendiri + form pengajuan baru.
class PengajuanScreen extends StatefulWidget {
  /// Bila diisi, form pengajuan langsung terbuka dengan jenis ini.
  final String? initialJenis;
  const PengajuanScreen({super.key, this.initialJenis});

  @override
  State<PengajuanScreen> createState() => _PengajuanScreenState();
}

class _PengajuanScreenState extends State<PengajuanScreen> {
  late final Stream<List<PengajuanModel>> _stream =
      PengajuanService().streamSaya();

  @override
  void initState() {
    super.initState();
    if (widget.initialJenis != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openForm(widget.initialJenis!);
      });
    }
  }

  Future<void> _openForm(String jenis) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Ui.surface(context),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _FormSheet(initialJenis: jenis),
    );
    if (ok == true && mounted) {
      AppSnackbar.success(
          context, 'Pengajuan terkirim. Tunggu persetujuan pembimbing.',
          title: 'Berhasil Diajukan');
    }
  }

  Future<void> _batalkan(PengajuanModel p) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Batalkan pengajuan?'),
        content: Text(
            'Pengajuan ${p.jenisLabel.toLowerCase()} tanggal ${tanggalLabel(p.tanggal)} akan dihapus.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Tidak')),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.redAccent),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ya, Batalkan')),
        ],
      ),
    );
    if (yakin != true) return;
    try {
      await PengajuanService().batalkan(p.id);
      if (mounted) {
        AppSnackbar.info(context, 'Pengajuan dibatalkan.', title: 'Dibatalkan');
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.error(context, 'Pengajuan belum bisa dibatalkan.',
            title: 'Gagal');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(PengajuanModel.izin),
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajukan', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: StreamBuilder<List<PengajuanModel>>(
        stream: _stream,
        builder: (context, snap) {
          final list = snap.data ?? const <PengajuanModel>[];
          final menunggu = list.where((p) => p.menunggu).length;
          final setuju = list.where((p) => p.disetujui).length;
          return Column(
            children: [
              _Header(menunggu: menunggu, disetujui: setuju, total: list.length),
              Expanded(child: _content(snap, list)),
            ],
          );
        },
      ),
    );
  }

  Widget _content(AsyncSnapshot<List<PengajuanModel>> snap,
      List<PengajuanModel> list) {
    if (snap.hasError) {
      return ListView(padding: const EdgeInsets.all(18), children: [
        StateCard(
          icon: Icons.lock_outline_rounded,
          title: 'Pengajuan belum bisa dimuat',
          message:
              'Pastikan aturan Firestore untuk koleksi "pengajuan" sudah dipasang.\n${snap.error}',
        ),
      ]);
    }
    if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.primaryGreen));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        Row(children: [
          Expanded(
              child: _QuickType(
                  jenis: PengajuanModel.izin,
                  onTap: () => _openForm(PengajuanModel.izin))),
          const SizedBox(width: 10),
          Expanded(
              child: _QuickType(
                  jenis: PengajuanModel.sakit,
                  onTap: () => _openForm(PengajuanModel.sakit))),
          const SizedBox(width: 10),
          Expanded(
              child: _QuickType(
                  jenis: PengajuanModel.telat,
                  onTap: () => _openForm(PengajuanModel.telat))),
        ]),
        const SizedBox(height: 22),
        const SectionHeader(title: 'Pengajuan Saya'),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const StateCard(
            icon: Icons.inbox_outlined,
            title: 'Belum ada pengajuan',
            message:
                'Tidak bisa hadir atau akan datang terlambat? Ajukan di sini supaya pembimbing tahu.',
          )
        else
          for (final p in list)
            _PengajuanTile(
              p: p,
              onCancel: p.menunggu ? () => _batalkan(p) : null,
            ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final int menunggu;
  final int disetujui;
  final int total;
  const _Header(
      {required this.menunggu, required this.disetujui, required this.total});

  @override
  Widget build(BuildContext context) {
    Widget stat(String v, String l) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .13),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withValues(alpha: .15)),
            ),
            child: Column(children: [
              Text(v,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      height: 1.1,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 3),
              Text(l,
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w700)),
            ]),
          ),
        );
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.gradientPrimary,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: AppShadow.lifted,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 20, 20),
          child: Column(children: [
            Row(children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              ),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Izin, Sakit & Telat',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w900)),
                    SizedBox(height: 2),
                    Text('Beri kabar ke pembimbing dengan mudah',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Row(children: [
                stat('$total', 'Total'),
                const SizedBox(width: 9),
                stat('$menunggu', 'Menunggu'),
                const SizedBox(width: 9),
                stat('$disetujui', 'Disetujui'),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _QuickType extends StatelessWidget {
  final String jenis;
  final VoidCallback onTap;
  const _QuickType({required this.jenis, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = jenisColor(jenis);
    final label = jenis == PengajuanModel.izin
        ? 'Izin'
        : (jenis == PengajuanModel.sakit ? 'Sakit' : 'Telat');
    return Material(
      color: Ui.tint(context, c, .10),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: Ui.tint(context, c, .18), shape: BoxShape.circle),
              child: Icon(jenisIcon(jenis), color: c, size: 23),
            ),
            const SizedBox(height: 8),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: Ui.text(context))),
          ]),
        ),
      ),
    );
  }
}

class _PengajuanTile extends StatelessWidget {
  final PengajuanModel p;
  final VoidCallback? onCancel;
  const _PengajuanTile({required this.p, this.onCancel});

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
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: Ui.tint(context, c),
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(jenisIcon(p.jenis), color: c, size: 23),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.jenisLabel,
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: Ui.text(context))),
                  const SizedBox(height: 2),
                  Text(
                      p.jenis == PengajuanModel.telat && p.jam.isNotEmpty
                          ? '${tanggalLabel(p.tanggal)} · tiba ±${p.jam} WIB'
                          : tanggalLabel(p.tanggal),
                      style: TextStyle(fontSize: 11, color: Ui.muted(context))),
                ],
              ),
            ),
            StatusPill(label: p.statusLabel, color: statusColor(p)),
          ]),
          const SizedBox(height: 10),
          Text(p.alasan,
              style: TextStyle(
                  fontSize: 12.5, height: 1.45, color: Ui.text(context))),
          if (p.catatan.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Ui.tint(context, statusColor(p), .08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('Catatan pembimbing: ${p.catatan}',
                  style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: Ui.text(context))),
            ),
          ],
          if (onCancel != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onCancel,
                icon: const Icon(Icons.close_rounded, size: 16),
                label: const Text('Batalkan'),
                style:
                    TextButton.styleFrom(foregroundColor: AppColors.redAccent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FormSheet extends StatefulWidget {
  final String initialJenis;
  const _FormSheet({required this.initialJenis});

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  late String _jenis = widget.initialJenis;
  late DateTime _tanggal = _hariIni();
  TimeOfDay _jam = const TimeOfDay(hour: 8, minute: 30);
  final _alasan = TextEditingController();
  bool _saving = false;

  static DateTime _hariIni() {
    final w = Wib.dateOnly(Wib.now());
    return DateTime(w.year, w.month, w.day);
  }

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  String _jamText() =>
      '${_jam.hour.toString().padLeft(2, '0')}:${_jam.minute.toString().padLeft(2, '0')}';

  Future<void> _pilihTanggal() async {
    final today = _hariIni();
    final d = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: today,
      lastDate: today.add(const Duration(days: 60)),
    );
    if (d != null) setState(() => _tanggal = d);
  }

  Future<void> _pilihJam() async {
    final t = await showTimePicker(context: context, initialTime: _jam);
    if (t != null) setState(() => _jam = t);
  }

  Future<void> _kirim() async {
    setState(() => _saving = true);
    try {
      await PengajuanService().ajukan(
        jenis: _jenis,
        tanggal: _tanggal,
        alasan: _alasan.text,
        jam: _jenis == PengajuanModel.telat ? _jamText() : '',
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppSnackbar.error(context, e.toString().replaceAll('Exception: ', ''),
            title: 'Gagal Mengajukan');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final c = jenisColor(_jenis);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + inset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                    color: Ui.line(context),
                    borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 16),
            Text('Buat Pengajuan',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Ui.text(context))),
            const SizedBox(height: 14),
            Row(children: [
              for (final j in const [
                PengajuanModel.izin,
                PengajuanModel.sakit,
                PengajuanModel.telat
              ])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                        right: j == PengajuanModel.telat ? 0 : 8),
                    child: ChoiceChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(
                          j == PengajuanModel.izin
                              ? 'Izin'
                              : (j == PengajuanModel.sakit ? 'Sakit' : 'Telat'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      avatar: Icon(jenisIcon(j),
                          size: 16,
                          color: _jenis == j ? Colors.white : jenisColor(j)),
                      selected: _jenis == j,
                      selectedColor: jenisColor(j),
                      labelStyle: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: _jenis == j ? Colors.white : Ui.text(context)),
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _jenis = j),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            Text(
              _jenis == PengajuanModel.telat
                  ? 'Beri tahu pembimbing kalau kamu akan datang terlambat.'
                  : (_jenis == PengajuanModel.sakit
                      ? 'Ajukan jika kamu sakit dan tidak bisa hadir.'
                      : 'Ajukan jika ada keperluan dan tidak bisa hadir.'),
              style: TextStyle(fontSize: 11.5, color: Ui.muted(context)),
            ),
            const SizedBox(height: 14),
            _PickerField(
              icon: Icons.calendar_month_rounded,
              label: 'Tanggal',
              value: Wib.tanggalPanjang(
                  DateTime.utc(_tanggal.year, _tanggal.month, _tanggal.day)),
              onTap: _pilihTanggal,
              color: c,
            ),
            if (_jenis == PengajuanModel.telat) ...[
              const SizedBox(height: 10),
              _PickerField(
                icon: Icons.access_time_rounded,
                label: 'Perkiraan tiba',
                value: '${_jamText()} WIB',
                onTap: _pilihJam,
                color: c,
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _alasan,
              maxLines: 3,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Alasan',
                hintText: 'Tulis alasan singkat dan jelas',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _saving ? null : _kirim,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(_saving ? 'Mengirim...' : 'Kirim Pengajuan',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Color color;
  const _PickerField({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Ui.line(context)),
          ),
          child: Row(children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(fontSize: 10.5, color: Ui.muted(context))),
                  const SizedBox(height: 2),
                  Text(value,
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Ui.text(context))),
                ],
              ),
            ),
            Icon(Icons.edit_calendar_rounded, color: Ui.muted(context), size: 18),
          ]),
        ),
      );
}
