import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/absensi_config.dart';
import '../models/pengajuan_model.dart';
import '../services/pengajuan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/ui_kit.dart';
import 'pengajuan_screen.dart';

/// Laporan kehadiran seluruh peserta PKL per tanggal (untuk pembimbing/admin).
/// Membedakan: tepat waktu, terlambat, izin, sakit, dan belum/tidak hadir.
class LaporanScreen extends StatefulWidget {
  const LaporanScreen({super.key});
  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _Row {
  final String uid;
  final String nama;
  final String sekolah;
  final DateTime? wib; // null = belum absen
  final PengajuanModel? izin; // izin/sakit disetujui (hanya bila belum absen)
  final PengajuanModel? telatInfo; // pemberitahuan telat disetujui
  _Row(this.uid, this.nama, this.sekolah, this.wib, this.izin, this.telatInfo);

  bool get hadir => wib != null;
  bool get telat => wib != null && Wib.isLate(wib!);
  bool get isIzin => izin != null;
  int get group => hadir ? 0 : (isIzin ? 1 : 2);
}

class _LaporanScreenState extends State<LaporanScreen> {
  late DateTime _date = Wib.dateOnly(Wib.now());
  final _search = TextEditingController();
  String _query = '';
  String _filter = 'Semua';

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _usersStream =
      FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'pkl')
          .snapshots();
  late final Stream<List<PengajuanModel>> _pengStream =
      PengajuanService().streamSemua();

  Stream<QuerySnapshot<Map<String, dynamic>>> get _absenStream =>
      FirebaseFirestore.instance
          .collection('attendance')
          .where('timestamp',
              isGreaterThanOrEqualTo: Wib.startOfDayInstant(_date))
          .where('timestamp',
              isLessThan:
                  Wib.startOfDayInstant(_date.add(const Duration(days: 1))))
          .snapshots();

  // Stream absensi dibuat ulang hanya saat tanggal berubah.
  Stream<QuerySnapshot<Map<String, dynamic>>>? _absenCache;
  DateTime? _absenCacheDate;
  Stream<QuerySnapshot<Map<String, dynamic>>> get _absen {
    if (_absenCache == null || _absenCacheDate != _date) {
      _absenCache = _absenStream;
      _absenCacheDate = _date;
    }
    return _absenCache!;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
      helpText: 'Pilih tanggal laporan',
    );
    if (picked != null) {
      setState(() => _date = DateTime.utc(picked.year, picked.month, picked.day));
    }
  }

  void _shift(int days) =>
      setState(() => _date = _date.add(Duration(days: days)));

  bool get _isPast => _date.isBefore(Wib.dateOnly(Wib.now()));

  String _statusText(_Row r) {
    if (r.hadir) {
      return r.telat
          ? '${Wib.hhmm(r.wib!)} WIB (Terlambat +${Wib.lateMinutes(r.wib!)}m)'
          : '${Wib.hhmm(r.wib!)} WIB (Tepat waktu)';
    }
    if (r.isIzin) return r.izin!.jenisLabel;
    return _isPast ? 'Tidak hadir' : 'Belum absen';
  }

  String _buildText(List<_Row> rows) {
    final b = StringBuffer()
      ..writeln('LAPORAN KEHADIRAN PKL - HadirGo UNJANI')
      ..writeln(Wib.tanggalPanjang(_date))
      ..writeln();
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];
      b.writeln('${i + 1}. ${r.nama} - ${r.sekolah} - ${_statusText(r)}');
    }
    final hadir = rows.where((r) => r.hadir).length;
    final telat = rows.where((r) => r.telat).length;
    final izin = rows.where((r) => r.isIzin && r.izin!.jenis == PengajuanModel.izin).length;
    final sakit = rows.where((r) => r.isIzin && r.izin!.jenis == PengajuanModel.sakit).length;
    final belum = rows.where((r) => !r.hadir && !r.isIzin).length;
    b
      ..writeln()
      ..writeln(
          'Ringkasan: hadir $hadir (tepat ${hadir - telat}, terlambat $telat), izin $izin, sakit $sakit, ${_isPast ? 'tidak hadir' : 'belum absen'} $belum dari ${rows.length} peserta.');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _usersStream,
        builder: (context, userSnap) =>
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _absen,
          builder: (context, absSnap) => StreamBuilder<List<PengajuanModel>>(
            stream: _pengStream,
            builder: (context, pengSnap) =>
                _page(userSnap, absSnap, pengSnap.data ?? const <PengajuanModel>[]),
          ),
        ),
      ),
    );
  }

  Widget _page(
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> userSnap,
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> absSnap,
    List<PengajuanModel> peng,
  ) {
    final error = userSnap.hasError || absSnap.hasError;
    final loading =
        !(userSnap.hasData && absSnap.hasData) && !error;

    final first = <String, DateTime>{};
    for (final d in absSnap.data?.docs ??
        const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
      final m = d.data();
      final raw = m['timestamp'];
      final t = raw is Timestamp ? raw.toDate() : DateTime.now();
      final uid = (m['uidPkl'] ?? '').toString();
      final w = Wib.from(t);
      final cur = first[uid];
      if (cur == null || w.isBefore(cur)) first[uid] = w;
    }

    final key = PengajuanModel.key(_date);
    final izinMap = <String, PengajuanModel>{};
    final telatMap = <String, PengajuanModel>{};
    for (final p in peng) {
      if (!p.disetujui || p.tanggal != key) continue;
      if (p.isIzinAtauSakit) {
        izinMap[p.uidPkl] = p;
      } else {
        telatMap[p.uidPkl] = p;
      }
    }

    final all = <_Row>[
      for (final d in userSnap.data?.docs ??
          const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
        _Row(
          d.id,
          (d.data()['nama'] ?? d.data()['name'] ?? '-').toString(),
          (d.data()['asalSekolah'] ?? '-').toString(),
          first[d.id],
          first[d.id] == null ? izinMap[d.id] : null,
          telatMap[d.id],
        ),
    ]..sort((a, b) {
        if (a.group != b.group) return a.group.compareTo(b.group);
        if (a.hadir && b.hadir) return a.wib!.compareTo(b.wib!);
        return a.nama.toLowerCase().compareTo(b.nama.toLowerCase());
      });

    final hadir = all.where((r) => r.hadir).length;
    final telat = all.where((r) => r.telat).length;
    final tepat = hadir - telat;
    final izin = all.where((r) => r.isIzin && r.izin!.jenis == PengajuanModel.izin).length;
    final sakit = all.where((r) => r.isIzin && r.izin!.jenis == PengajuanModel.sakit).length;
    final belum = all.where((r) => !r.hadir && !r.isIzin).length;

    final q = _query.trim().toLowerCase();
    final rows = all.where((r) {
      if (q.isNotEmpty &&
          !r.nama.toLowerCase().contains(q) &&
          !r.sekolah.toLowerCase().contains(q)) {
        return false;
      }
      switch (_filter) {
        case 'Tepat':
          return r.hadir && !r.telat;
        case 'Terlambat':
          return r.telat;
        case 'Izin/Sakit':
          return r.isIzin;
        case 'Belum':
          return !r.hadir && !r.isIzin;
        default:
          return true;
      }
    }).toList();

    return Column(
      children: [
        _Header(
          date: _date,
          onPrev: () => _shift(-1),
          onNext: () => _shift(1),
          onPick: _pickDate,
          onCopy: all.isEmpty
              ? null
              : () async {
                  await Clipboard.setData(ClipboardData(text: _buildText(all)));
                  if (!mounted) return;
                  AppSnackbar.success(context,
                      'Laporan disalin. Tempel ke WhatsApp, Word, atau email.',
                      title: 'Laporan Disalin');
                },
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Row(children: [
                _Stat('Tepat', tepat, AppColors.primaryGreen),
                const SizedBox(width: 7),
                _Stat('Telat', telat, AppColors.redAccent),
                const SizedBox(width: 7),
                _Stat('Izin', izin, AppColors.blueAccent),
                const SizedBox(width: 7),
                _Stat('Sakit', sakit, AppColors.purpleAccent),
                const SizedBox(width: 7),
                _Stat(_isPast ? 'Alpa' : 'Belum', belum, const Color(0xFFB8860B)),
              ]),
              const SizedBox(height: 14),
              TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Cari nama atau sekolah',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final f in const [
                    'Semua',
                    'Tepat',
                    'Terlambat',
                    'Izin/Sakit',
                    'Belum'
                  ])
                    _FilterChip(
                      label: f,
                      selected: _filter == f,
                      onTap: () => setState(() => _filter = f),
                    ),
                ]),
              ),
              const SizedBox(height: 14),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primaryGreen)),
                )
              else if (error)
                const StateCard(
                  icon: Icons.cloud_off_outlined,
                  title: 'Data belum dapat dimuat',
                  message: 'Periksa koneksi internet Anda.',
                )
              else if (all.isEmpty)
                const StateCard(
                  icon: Icons.group_off_outlined,
                  title: 'Belum ada peserta PKL',
                  message: 'Tambahkan peserta dari menu Peserta.',
                )
              else if (rows.isEmpty)
                const StateCard(
                  icon: Icons.search_off_rounded,
                  title: 'Tidak ada hasil',
                  message: 'Coba ubah kata kunci atau filter.',
                )
              else
                for (final r in rows) _ReportTile(row: r, past: _isPast),
            ],
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final DateTime date;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPick;
  final VoidCallback? onCopy;
  const _Header({
    required this.date,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.ink, AppColors.forestGreen],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: AppShadow.lifted,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: Column(children: [
            Row(children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Laporan Kehadiran',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900)),
                    SizedBox(height: 2),
                    Text('Rekap harian seluruh peserta PKL',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: onCopy,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.goldAccent,
                  foregroundColor: AppColors.ink,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.copy_rounded, size: 17),
                label: const Text('Salin',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ]),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .13),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: .16)),
              ),
              child: Row(children: [
                IconButton(
                    onPressed: onPrev,
                    icon: const Icon(Icons.chevron_left_rounded,
                        color: Colors.white)),
                Expanded(
                  child: InkWell(
                    onTap: onPick,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.calendar_today_outlined,
                              size: 17, color: AppColors.goldAccent),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(Wib.tanggalPanjang(date),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                    onPressed: onNext,
                    icon: const Icon(Icons.chevron_right_rounded,
                        color: Colors.white)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _Stat(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: Ui.tint(context, color, .10),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(children: [
            Text('$value',
                style: TextStyle(
                    fontSize: 21,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: color)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                style: TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
          ]),
        ),
      );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip(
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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

class _ReportTile extends StatelessWidget {
  final _Row row;
  final bool past;
  const _ReportTile({required this.row, required this.past});

  @override
  Widget build(BuildContext context) {
    final w = row.wib;
    String label;
    Color color;
    IconData? icon;
    if (w != null) {
      color = row.telat ? AppColors.redAccent : AppColors.primaryGreen;
      label = row.telat
          ? '${Wib.hhmm(w)} · +${Wib.lateMinutes(w)}m'
          : '${Wib.hhmm(w)} · Tepat';
    } else if (row.isIzin) {
      color = jenisColor(row.izin!.jenis);
      icon = jenisIcon(row.izin!.jenis);
      label = row.izin!.jenisLabel.toUpperCase();
    } else {
      color = const Color(0xFFB8860B);
      label = past ? 'TIDAK HADIR' : 'BELUM ABSEN';
    }

    String? note;
    if (row.isIzin && row.izin!.alasan.isNotEmpty) note = row.izin!.alasan;
    if (row.telatInfo != null) {
      note = 'Memberi kabar telat, tiba ±${row.telatInfo!.jam} WIB';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: Ui.card(context, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            InitialsAvatar(name: row.nama, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(row.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: Ui.text(context))),
                  Text(row.sekolah,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontSize: 11.5, color: Ui.muted(context))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(label: label, color: color, icon: icon),
          ]),
          if (note != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Ui.tint(context, AppColors.blueAccent, .08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11, height: 1.35, color: Ui.muted(context))),
            ),
          ],
        ],
      ),
    );
  }
}
