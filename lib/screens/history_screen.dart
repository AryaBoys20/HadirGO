import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/absensi_config.dart';
import '../models/attendance_model.dart';
import '../models/pengajuan_model.dart';
import '../services/pengajuan_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/ui_kit.dart';

/// Riwayat absensi milik user yang sedang login.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _Entry {
  final DateTime date; // tanggal WIB (UTC 00:00)
  final DateTime wib; // waktu absen WIB
  _Entry(this.date, this.wib);
  bool get late => Wib.isLate(wib);
  String get monthKey =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _status = 'Semua';
  String? _monthKey; // null = semua bulan
  bool _kalender = false;
  Map<String, String> _izin = {};
  StreamSubscription<List<PengajuanModel>>? _pengSub;
  late Stream<List<AttendanceModel>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = FirestoreService().streamRiwayat();
    _pengSub = PengajuanService().streamSaya().listen((list) {
      if (!mounted) return;
      setState(() => _izin = {
            for (final p in list.where((p) => p.disetujui && p.isIzinAtauSakit))
              p.tanggal: p.jenis,
          });
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _pengSub?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _stream = FirestoreService().streamRiwayat());
    await Future.delayed(const Duration(milliseconds: 500));
  }

  /// Satu catatan per hari (absen paling awal), terbaru di atas.
  List<_Entry> _entries(List<AttendanceModel> list) {
    final map = <DateTime, DateTime>{};
    for (final a in list) {
      final w = Wib.from(a.timestamp);
      final d = Wib.dateOnly(w);
      final cur = map[d];
      if (cur == null || w.isBefore(cur)) map[d] = w;
    }
    return map.entries.map((e) => _Entry(e.key, e.value)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  String _monthLabel(String key) {
    final p = key.split('-');
    return '${Wib.bulan[int.parse(p[1]) - 1]} ${p[0]}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StreamBuilder<List<AttendanceModel>>(
        stream: _stream,
        builder: (context, snapshot) {
          final entries = _entries(snapshot.data ?? const []);
          final loading = snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData;

          return Column(
            children: [
              _Header(entries: entries),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primaryGreen,
                  onRefresh: _refresh,
                  child: _body(context, snapshot, entries, loading),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _salin(List<_Entry> items, String judul) {
    final b = StringBuffer('Rekap Absensi HadirGo\n$judul\n\n');
    for (final e in items) {
      b.writeln(
          '- ${Wib.hariPendek[e.date.weekday - 1]}, ${e.date.day} ${Ui.bulanSingkat(e.date.month)} ${e.date.year} · ${Wib.hhmm(e.wib)} WIB · ${e.late ? 'Terlambat ${Wib.lateMinutes(e.wib)} menit' : 'Tepat waktu'}');
    }
    final telat = items.where((e) => e.late).length;
    b.write(
        '\nTotal hadir: ${items.length} hari (tepat ${items.length - telat}, terlambat $telat)');
    Clipboard.setData(ClipboardData(text: b.toString()));
    AppSnackbar.success(context, 'Rekap absensi disalin ke clipboard.',
        title: 'Berhasil Disalin');
  }

  Widget _calendar(BuildContext context, String monthKey, List<_Entry> all) {
    final p = monthKey.split('-');
    final y = int.parse(p[0]);
    final m = int.parse(p[1]);
    final byDate = <DateTime, _Entry>{for (final e in all) e.date: e};
    final today = Wib.dateOnly(Wib.now());
    final days = DateTime.utc(y, m + 1, 0).day;
    final offset = DateTime.utc(y, m, 1).weekday - 1;

    final cells = <Widget>[
      for (var i = 0; i < offset; i++) const SizedBox.shrink(),
    ];
    for (var d = 1; d <= days; d++) {
      final date = DateTime.utc(y, m, d);
      final e = byDate[date];
      Color? bg;
      var fg = Ui.muted(context);
      if (e != null) {
        bg = e.late ? AppColors.redAccent : AppColors.primaryGreen;
        fg = Colors.white;
      } else if (_izin.containsKey(PengajuanModel.key(date))) {
        bg = Ui.tint(context, AppColors.blueAccent, .16);
        fg = AppColors.blueAccent;
      } else if (date.weekday <= 5 && date.isBefore(today)) {
        bg = Ui.tint(context, AppColors.redAccent, .10);
        fg = AppColors.redAccent;
      }
      cells.add(Container(
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: date == today
              ? Border.all(color: AppColors.goldAccent, width: 2)
              : null,
        ),
        child: Text('$d',
            style: TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w800, color: fg)),
      ));
    }

    Widget legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(t, style: TextStyle(fontSize: 10.5, color: Ui.muted(context))),
        ]);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: Ui.card(context, radius: 22),
      child: Column(
        children: [
          Text('${Wib.bulan[m - 1]} $y',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Ui.text(context))),
          const SizedBox(height: 10),
          Row(children: [
            for (final l in Wib.hariPendek)
              Expanded(
                child: Center(
                  child: Text(l,
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Ui.muted(context))),
                ),
              ),
          ]),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: cells,
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 14, runSpacing: 6, children: [
            legend(AppColors.primaryGreen, 'Tepat waktu'),
            legend(AppColors.redAccent, 'Terlambat'),
            legend(AppColors.blueAccent, 'Izin/Sakit'),
            legend(Ui.tint(context, AppColors.redAccent, .25), 'Tidak hadir'),
          ]),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AsyncSnapshot<List<AttendanceModel>> snap,
      List<_Entry> all, bool loading) {
    if (loading) {
      return ListView(children: const [
        SizedBox(height: 80),
        Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
      ]);
    }
    if (snap.hasError) {
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          StateCard(
            icon: Icons.cloud_off_rounded,
            title: 'Gagal memuat riwayat',
            message:
                'Riwayat absensi belum bisa dimuat.\n${snap.error ?? ''}',
            actionLabel: 'Coba Lagi',
            onAction: _refresh,
          ),
        ],
      );
    }
    if (all.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(18),
        children: const [
          StateCard(
            icon: Icons.event_busy_rounded,
            title: 'Belum ada absensi',
            message:
                'Catatan kehadiran akan muncul di sini setelah kamu melakukan absensi.',
          ),
        ],
      );
    }

    final months = <String>[];
    for (final e in all) {
      if (!months.contains(e.monthKey)) months.add(e.monthKey);
    }
    // Bila bulan terpilih sudah tidak ada datanya, kembali ke semua.
    final activeMonth = months.contains(_monthKey) ? _monthKey : null;

    final filtered = all.where((e) {
      if (activeMonth != null && e.monthKey != activeMonth) return false;
      if (_status == 'Tepat waktu') return !e.late;
      if (_status == 'Terlambat') return e.late;
      return true;
    }).toList();

    // Kelompokkan per bulan (urutan sudah menurun).
    final groups = <String, List<_Entry>>{};
    for (final e in filtered) {
      groups.putIfAbsent(e.monthKey, () => <_Entry>[]).add(e);
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'Semua bulan',
                icon: Icons.calendar_view_month_rounded,
                selected: activeMonth == null,
                onTap: () => setState(() => _monthKey = null),
              ),
              for (final m in months.take(6))
                _FilterChip(
                  label: _monthLabel(m),
                  selected: activeMonth == m,
                  onTap: () => setState(() => _monthKey = m),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _FilterChip(
              label: 'Daftar',
              icon: Icons.view_agenda_rounded,
              selected: !_kalender,
              dense: true,
              onTap: () => setState(() => _kalender = false),
            ),
            _FilterChip(
              label: 'Kalender',
              icon: Icons.calendar_month_rounded,
              selected: _kalender,
              dense: true,
              onTap: () => setState(() => _kalender = true),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () {
                final bulan = activeMonth ?? months.first;
                final items = _kalender
                    ? all.where((e) => e.monthKey == bulan).toList()
                    : filtered;
                _salin(items,
                    _kalender || activeMonth != null ? _monthLabel(bulan) : 'Semua bulan');
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Salin'),
            ),
          ],
        ),
        if (!_kalender) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              for (final s in const ['Semua', 'Tepat waktu', 'Terlambat'])
                _FilterChip(
                  label: s,
                  selected: _status == s,
                  dense: true,
                  onTap: () => setState(() => _status = s),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        if (_kalender)
          _calendar(context, activeMonth ?? months.first, all)
        else if (filtered.isEmpty)
          StateCard(
            icon: Icons.search_off_rounded,
            title: 'Tidak ada catatan',
            message: 'Belum ada data untuk filter yang dipilih.',
            actionLabel: 'Reset Filter',
            onAction: () => setState(() {
              _status = 'Semua';
              _monthKey = null;
            }),
          )
        else
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 4),
              child: Row(
                children: [
                  Text(_monthLabel(g.key),
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Ui.text(context))),
                  const SizedBox(width: 8),
                  StatusPill(
                      label: '${g.value.length} HARI',
                      color: AppColors.primaryGreen),
                ],
              ),
            ),
            for (final e in g.value) _HistoryTile(entry: e),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

// ===================== KOMPONEN =====================

class _Header extends StatelessWidget {
  final List<_Entry> entries;
  const _Header({required this.entries});

  @override
  Widget build(BuildContext context) {
    final total = entries.length;
    final telat = entries.where((e) => e.late).length;
    final tepat = total - telat;
    final pct = total == 0 ? 0 : (tepat / total * 100).round();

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
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (Navigator.of(context).canPop())
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(12),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.arrow_back_rounded,
                              color: Colors.white),
                        ),
                      ),
                    ),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Riwayat Absensi',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -.3)),
                        SizedBox(height: 2),
                        Text('Catatan kehadiran kamu selama PKL',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 12)),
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
                    child: const Icon(Icons.history_rounded,
                        color: Colors.white, size: 23),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: _HeaderStat(value: '$total', label: 'Total hadir')),
                  const SizedBox(width: 9),
                  Expanded(child: _HeaderStat(value: '$tepat', label: 'Tepat waktu')),
                  const SizedBox(width: 9),
                  Expanded(child: _HeaderStat(value: '$telat', label: 'Terlambat')),
                  const SizedBox(width: 9),
                  Expanded(child: _HeaderStat(value: '$pct%', label: 'Ketepatan')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  final String value;
  final String label;
  const _HeaderStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: .15)),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    height: 1.1,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final bool dense;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : Ui.muted(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.primaryGreen : Ui.surface(context),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(
                horizontal: dense ? 13 : 14, vertical: dense ? 8 : 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: selected ? AppColors.primaryGreen : Ui.line(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: fg),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: TextStyle(
                        color: fg,
                        fontSize: dense ? 11.5 : 12,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final _Entry entry;
  const _HistoryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final late = entry.late;
    final color = late ? AppColors.redAccent : AppColors.primaryGreen;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: Ui.card(context, radius: 18),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 56,
            decoration: BoxDecoration(
              color: Ui.tint(context, color),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${entry.date.day}',
                    style: TextStyle(
                        fontSize: 20,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        color: color)),
                Text(Wib.hariPendek[entry.date.weekday - 1].toUpperCase(),
                    style: TextStyle(
                        fontSize: 9,
                        letterSpacing: .6,
                        fontWeight: FontWeight.w800,
                        color: color)),
              ],
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(Wib.tanggalPanjang(entry.date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Ui.text(context))),
                const SizedBox(height: 4),
                Text(
                    late
                        ? 'Masuk melewati batas 08:20 WIB'
                        : 'Masuk sebelum batas 08:20 WIB',
                    style: TextStyle(fontSize: 10.5, color: Ui.muted(context))),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(Wib.hhmm(entry.wib),
                  style: TextStyle(
                      fontSize: 18,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      color: Ui.text(context))),
              const SizedBox(height: 5),
              StatusPill(
                label: late ? '+${Wib.lateMinutes(entry.wib)} MNT' : 'TEPAT',
                color: color,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
