import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/absensi_config.dart';
import '../models/attendance_model.dart';
import '../models/pengajuan_model.dart';
import '../services/pengajuan_service.dart';
import 'pengajuan_screen.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Beranda peserta PKL: status absen hari ini, ringkasan bulan ini,
/// kehadiran minggu ini, dan aktivitas terakhir. Semua data asli dari Firestore.
class PklBerandaScreen extends StatefulWidget {
  final VoidCallback onScan;
  final VoidCallback onOpenRiwayat;

  const PklBerandaScreen({
    super.key,
    required this.onScan,
    required this.onOpenRiwayat,
  });

  @override
  State<PklBerandaScreen> createState() => _PklBerandaScreenState();
}

class _PklBerandaScreenState extends State<PklBerandaScreen> {
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _userStream;
  late Stream<List<AttendanceModel>> _riwayatStream;
  late Stream<List<PengajuanModel>> _pengStream;
  Timer? _ticker;
  DateTime _now = Wib.now();

  @override
  void initState() {
    super.initState();
    _initStreams();
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = Wib.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _initStreams() {
    _userStream = _uid.isEmpty
        ? const Stream.empty()
        : FirebaseFirestore.instance.collection('users').doc(_uid).snapshots();
    _riwayatStream = FirestoreService().streamRiwayat();
    _pengStream = PengajuanService().streamSaya();
  }

  void _openPengajuan(String? jenis) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PengajuanScreen(initialJenis: jenis)),
    );
  }

  Future<void> _refresh() async {
    setState(() {
      _now = Wib.now();
      _initStreams();
    });
    await Future.delayed(const Duration(milliseconds: 500));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: RefreshIndicator(
        color: AppColors.primaryGreen,
        onRefresh: _refresh,
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _userStream,
          builder: (context, userSnap) {
            final u = userSnap.data?.data() ?? {};
            final nama = (u['nama'] ?? u['name'] ?? 'Peserta PKL').toString();
            final sekolah = (u['asalSekolah'] ?? '-').toString();
            final jurusan = (u['jurusan'] ?? '').toString();
            final foto = u['photoUrl'];
            final photo = (foto is String && foto.isNotEmpty) ? foto : null;

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _Header(
                  nama: nama,
                  sekolah: sekolah,
                  jurusan: jurusan,
                  photo: photo,
                  now: _now,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                  child: StreamBuilder<List<AttendanceModel>>(
                    stream: _riwayatStream,
                    builder: (context, snap) => _buildBody(snap),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(AsyncSnapshot<List<AttendanceModel>> snap) {
    if (snap.hasError) {
      return StateCard(
        icon: Icons.cloud_off_rounded,
        title: 'Tidak ada koneksi',
        message:
            'Status kehadiran belum bisa dimuat. Periksa internet Anda lalu coba lagi.',
        actionLabel: 'Coba Lagi',
        onAction: _refresh,
      );
    }
    if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: Center(
            child: CircularProgressIndicator(color: AppColors.primaryGreen)),
      );
    }

    return StreamBuilder<List<PengajuanModel>>(
      stream: _pengStream,
      builder: (context, pSnap) => _content(
        snap.data ?? const <AttendanceModel>[],
        pSnap.data ?? const <PengajuanModel>[],
      ),
    );
  }

  Widget _content(List<AttendanceModel> data, List<PengajuanModel> peng) {
    final rekap = _Rekap.from(data, _now);
    final todayKey = PengajuanModel.key(rekap.today);
    final approved = peng.where((p) => p.disetujui).toList();
    PengajuanModel? izinHariIni;
    PengajuanModel? telatHariIni;
    for (final p in approved) {
      if (p.tanggal != todayKey) continue;
      if (p.isIzinAtauSakit) {
        izinHariIni ??= p;
      } else {
        telatHariIni ??= p;
      }
    }
    final izinKeys = <String, String>{
      for (final p in approved.where((p) => p.isIzinAtauSakit)) p.tanggal: p.jenis,
    };
    final menunggu = peng.where((p) => p.menunggu).length;
    final sesi = _Sesi.of(_now);
    final recent = rekap.perDay.keys.toList()..sort((a, b) => b.compareTo(a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StatusCard(
          todayEntry: rekap.todayEntry,
          sesi: sesi,
          now: _now,
          onScan: widget.onScan,
          izinHariIni: izinHariIni,
          telatHariIni: telatHariIni,
        ),
        const SizedBox(height: 14),
        _PengajuanCard(menunggu: menunggu, onOpen: _openPengajuan),
        const SizedBox(height: 24),
        SectionHeader(
          title: 'Kehadiran Minggu Ini',
          subtitle: 'Senin sampai Jumat',
        ),
        const SizedBox(height: 12),
        _WeekStrip(days: rekap.weekDays(_now, izinKeys)),
        const SizedBox(height: 24),
        SectionHeader(
          title: 'Ringkasan ${Wib.bulan[rekap.today.month - 1]}',
          subtitle: 'Rekap kehadiran bulan berjalan',
        ),
        const SizedBox(height: 12),
        _MonthCard(rekap: rekap),
        const SizedBox(height: 24),
        SectionHeader(
          title: 'Aktivitas Terakhir',
          actionLabel: 'Lihat Semua',
          onAction: widget.onOpenRiwayat,
        ),
        const SizedBox(height: 12),
        if (recent.isEmpty)
          const StateCard(
            icon: Icons.event_busy_rounded,
            title: 'Belum ada absensi',
            message:
                'Catatan kehadiran akan muncul di sini setelah kamu melakukan scan QR pertama.',
          )
        else
          for (final d in recent.take(3))
            _RecentTile(date: d, wib: rekap.perDay[d]!),
        const SizedBox(height: 14),
        const _GuideCard(),
      ],
    );
  }
}

// ===================== DATA =====================

class _Rekap {
  /// Tanggal (UTC, 00:00) -> waktu absen paling awal pada hari itu (WIB).
  final Map<DateTime, DateTime> perDay;
  final DateTime today;
  _Rekap(this.perDay, this.today);

  factory _Rekap.from(List<AttendanceModel> list, DateTime nowWib) {
    final map = <DateTime, DateTime>{};
    for (final a in list) {
      final w = Wib.from(a.timestamp);
      final d = Wib.dateOnly(w);
      final cur = map[d];
      if (cur == null || w.isBefore(cur)) map[d] = w;
    }
    return _Rekap(map, Wib.dateOnly(nowWib));
  }

  DateTime? get todayEntry => perDay[today];

  List<DateTime> get _monthDays => perDay.keys
      .where((d) => d.year == today.year && d.month == today.month)
      .toList();

  int get hadir => _monthDays.length;
  int get telat => _monthDays.where((d) => Wib.isLate(perDay[d]!)).length;
  int get tepat => hadir - telat;

  int get hariKerja {
    var n = 0;
    for (var d = 1; d <= today.day; d++) {
      if (DateTime.utc(today.year, today.month, d).weekday <= 5) n++;
    }
    return n;
  }

  double get pctHadir =>
      hariKerja == 0 ? 0.0 : (hadir / hariKerja).clamp(0.0, 1.0).toDouble();

  /// Jumlah hari kerja berturut-turut yang hadir (hari ini belum wajib).
  int get streak {
    var day = today;
    if (!perDay.containsKey(day)) day = day.subtract(const Duration(days: 1));
    var n = 0;
    for (var i = 0; i < 400; i++) {
      if (day.weekday > 5) {
        day = day.subtract(const Duration(days: 1));
        continue;
      }
      if (!perDay.containsKey(day)) break;
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    return n;
  }

  List<_DayState> weekDays(DateTime nowWib,
      [Map<String, String> izin = const {}]) {
    final monday = today.subtract(Duration(days: nowWib.weekday - 1));
    return List.generate(5, (i) {
      final day = monday.add(Duration(days: i));
      final w = perDay[day];
      _DayKind kind;
      if (w != null) {
        kind = Wib.isLate(w) ? _DayKind.telat : _DayKind.tepat;
      } else if (izin.containsKey(PengajuanModel.key(day))) {
        kind = _DayKind.izin;
      } else if (day.isAfter(today)) {
        kind = _DayKind.depan;
      } else if (day == today) {
        kind = _DayKind.hariIni;
      } else {
        kind = _DayKind.absen;
      }
      return _DayState(Wib.hariPendek[i], kind, w == null ? '-' : Wib.hhmm(w),
          day == today);
    });
  }
}

enum _DayKind { tepat, telat, izin, absen, hariIni, depan }

class _DayState {
  final String label;
  final _DayKind kind;
  final String time;
  final bool isToday;
  _DayState(this.label, this.kind, this.time, this.isToday);
}

class _Sesi {
  final String title;
  final String sub;
  final Color color;
  final IconData icon;
  final bool aktif;
  const _Sesi(this.title, this.sub, this.color, this.icon, this.aktif);

  static _Sesi of(DateTime now) {
    if (now.weekday > 5) {
      return const _Sesi('Hari libur', 'Tidak ada sesi absensi di akhir pekan',
          Color(0xFF8A94A6), Icons.weekend_rounded, false);
    }
    final t = Wib.timeOfDay(now);
    if (t < AbsensiConfig.sesiMulai) {
      return const _Sesi('Sesi belum dibuka', 'Dibuka pukul 07:30 WIB',
          AppColors.goldAccent, Icons.schedule_rounded, false);
    }
    if (t <= AbsensiConfig.sesiSelesai) {
      return const _Sesi('Sesi absensi dibuka', 'Tepat waktu hingga 08:20 WIB',
          AppColors.primaryGreen, Icons.qr_code_scanner_rounded, true);
    }
    return const _Sesi('Sesi pagi telah berakhir',
        'Kamu belum tercatat hari ini', AppColors.redAccent,
        Icons.event_busy_rounded, true);
  }
}

// ===================== KOMPONEN =====================

class _Bubble extends StatelessWidget {
  final double size;
  final double alpha;
  const _Bubble(this.size, this.alpha);

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: alpha),
        ),
      );
}

class _Header extends StatelessWidget {
  final String nama;
  final String sekolah;
  final String jurusan;
  final String? photo;
  final DateTime now;

  const _Header({
    required this.nama,
    required this.sekolah,
    required this.jurusan,
    required this.photo,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final sub = [
      if (sekolah.isNotEmpty && sekolah != '-') sekolah,
      if (jurusan.isNotEmpty) jurusan,
    ].join(' • ');

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.gradientPrimary,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: AppShadow.lifted,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        child: Stack(
          children: [
            const Positioned(right: -40, top: -36, child: _Bubble(170, .06)),
            const Positioned(left: -34, bottom: -56, child: _Bubble(150, .05)),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: .22)),
                          ),
                          child: const Icon(Icons.fingerprint_rounded,
                              color: Colors.white, size: 26),
                        ),
                        const SizedBox(width: 11),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('HadirGo',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -.3)),
                              Text('PORTAL PESERTA PKL',
                                  style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 9,
                                      letterSpacing: 1.3,
                                      fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                        InitialsAvatar(
                          name: nama,
                          photoUrl: photo,
                          size: 44,
                          background: Colors.white.withValues(alpha: .18),
                          foreground: Colors.white,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text('${Ui.greeting(now)},',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 3),
                    Text(
                      nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -.5,
                        height: 1.15,
                      ),
                    ),
                    if (sub.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Row(
                        children: [
                          const Icon(Icons.school_outlined,
                              size: 16, color: Colors.white70),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _GlassChip(
                            icon: Icons.calendar_month_rounded,
                            label: Wib.tanggalPanjang(now)),
                        _GlassChip(
                            icon: Icons.access_time_rounded,
                            label: '${Wib.hhmm(now)} WIB'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _GlassChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: .16)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 15),
            const SizedBox(width: 8),
            Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

class _StatusCard extends StatelessWidget {
  final DateTime? todayEntry;
  final _Sesi sesi;
  final DateTime now;
  final VoidCallback onScan;
  final PengajuanModel? izinHariIni;
  final PengajuanModel? telatHariIni;

  const _StatusCard({
    required this.todayEntry,
    required this.sesi,
    required this.now,
    required this.onScan,
    this.izinHariIni,
    this.telatHariIni,
  });

  @override
  Widget build(BuildContext context) {
    final entry = todayEntry;
    if (entry != null) return _done(context, entry);
    final izin = izinHariIni;
    if (izin != null) return _izin(context, izin);
    return _pending(context);
  }

  Widget _izin(BuildContext context, PengajuanModel p) {
    final color = jenisColor(p.jenis);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: Ui.card(context, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Ui.tint(context, color),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(jenisIcon(p.jenis), color: color, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${p.jenisLabel} Disetujui',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Ui.text(context))),
                  const SizedBox(height: 3),
                  Text('Kamu tidak perlu scan QR hari ini.',
                      style:
                          TextStyle(fontSize: 11.5, color: Ui.muted(context))),
                ],
              ),
            ),
            StatusPill(label: p.jenisLabel.toUpperCase(), color: color),
          ]),
          if (p.catatan.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Catatan pembimbing: ${p.catatan}',
                style: TextStyle(
                    fontSize: 11.5, height: 1.4, color: Ui.muted(context))),
          ],
        ],
      ),
    );
  }

  Widget _done(BuildContext context, DateTime wib) {
    final late = Wib.isLate(wib);
    final color = late ? AppColors.redAccent : AppColors.primaryGreen;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: Ui.card(context, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Ui.tint(context, color),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  late ? Icons.warning_amber_rounded : Icons.verified_rounded,
                  color: color,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kehadiran Tercatat',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Ui.text(context))),
                    const SizedBox(height: 3),
                    Text('Absensi hari ini sudah masuk ke sistem.',
                        style:
                            TextStyle(fontSize: 11.5, color: Ui.muted(context))),
                  ],
                ),
              ),
              StatusPill(
                  label: late ? 'TERLAMBAT' : 'TEPAT WAKTU', color: color),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Ui.tint(context, color, .08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Waktu masuk',
                          style: TextStyle(
                              fontSize: 11, color: Ui.muted(context))),
                      const SizedBox(height: 2),
                      Text(
                        late
                            ? 'Lewat ${Wib.lateMinutes(wib)} menit dari batas 08:20'
                            : 'Sebelum batas 08:20 WIB',
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: color),
                      ),
                    ],
                  ),
                ),
                Text(Wib.hhmm(wib),
                    style: TextStyle(
                        fontSize: 34,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        color: Ui.text(context))),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text('WIB',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Ui.muted(context))),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pending(BuildContext context) {
    final weekday = now.weekday <= 5;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: Ui.card(context, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Ui.tint(context, sesi.color),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(sesi.icon, color: sesi.color, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sesi.title,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Ui.text(context))),
                    const SizedBox(height: 3),
                    Text(sesi.sub,
                        style:
                            TextStyle(fontSize: 11.5, color: Ui.muted(context))),
                  ],
                ),
              ),
              const StatusPill(
                  label: 'BELUM ABSEN', color: AppColors.goldAccent),
            ],
          ),
          if (telatHariIni != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Ui.tint(context, AppColors.goldAccent, .16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                const Icon(Icons.schedule_rounded,
                    color: Color(0xFFB8860B), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      'Pemberitahuan telat disetujui, tiba ±${telatHariIni!.jam} WIB. Tetap scan QR saat sampai.',
                      style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          fontWeight: FontWeight.w700,
                          color: Ui.text(context))),
                ),
              ]),
            ),
          ],
          if (weekday) ...[
            const SizedBox(height: 18),
            _SessionTimeline(now: now),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: onScan,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 21),
                label: const Text('Scan QR Absensi',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Garis waktu sesi: 07:30 buka, 08:20 batas tepat waktu, 09:00 tutup.
class _SessionTimeline extends StatelessWidget {
  final DateTime now;
  const _SessionTimeline({required this.now});

  double _frac(double v) => v.clamp(0.0, 1.0).toDouble();

  @override
  Widget build(BuildContext context) {
    final menit =
        (Wib.timeOfDay(now) - AbsensiConfig.sesiMulai).inMinutes.toDouble();
    final f1 = _frac(menit / 50);
    final f2 = _frac((menit - 50) / 40);
    final track = Ui.dark(context) ? Colors.white12 : const Color(0xFFE9EEEA);
    final small = TextStyle(
        fontSize: 10.5, color: Ui.muted(context), fontWeight: FontWeight.w700);

    Widget seg(double f, Color c) => Container(
          height: 7,
          decoration: BoxDecoration(
              color: track, borderRadius: BorderRadius.circular(8)),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: f,
            child: Container(
              decoration: BoxDecoration(
                  color: c, borderRadius: BorderRadius.circular(8)),
            ),
          ),
        );

    return Column(
      children: [
        Row(
          children: [
            Expanded(flex: 50, child: seg(f1, AppColors.primaryGreen)),
            const SizedBox(width: 4),
            Expanded(flex: 40, child: seg(f2, AppColors.redAccent)),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              flex: 50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text('07:30 buka', style: small), Text('08:20', style: small)],
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              flex: 40,
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('09:00 tutup', style: small),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const _Legend(color: AppColors.primaryGreen, label: 'Tepat waktu'),
            const SizedBox(width: 14),
            const _Legend(color: AppColors.redAccent, label: 'Terlambat'),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(fontSize: 10.5, color: Ui.muted(context))),
        ],
      );
}

class _PengajuanCard extends StatelessWidget {
  final int menunggu;
  final ValueChanged<String?> onOpen;
  const _PengajuanCard({required this.menunggu, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    Widget btn(String jenis, String label) {
      final c = jenisColor(jenis);
      return Expanded(
        child: Material(
          color: Ui.tint(context, c, .10),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onOpen(jenis),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Column(children: [
                Icon(jenisIcon(jenis), color: c, size: 21),
                const SizedBox(height: 5),
                Text(label,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Ui.text(context))),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: Ui.card(context, radius: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => onOpen(null),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Izin, Sakit & Telat',
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color: Ui.text(context))),
                    const SizedBox(height: 2),
                    Text(
                        menunggu > 0
                            ? '$menunggu pengajuan menunggu persetujuan'
                            : 'Tidak bisa hadir atau akan telat? Beri kabar.',
                        style: TextStyle(
                            fontSize: 11,
                            color: menunggu > 0
                                ? const Color(0xFFB8860B)
                                : Ui.muted(context),
                            fontWeight:
                                menunggu > 0 ? FontWeight.w800 : FontWeight.w400)),
                  ],
                ),
              ),
              Text('Riwayat',
                  style: TextStyle(
                      color: Ui.accent(context),
                      fontWeight: FontWeight.w800,
                      fontSize: 12)),
              Icon(Icons.chevron_right_rounded,
                  size: 18, color: Ui.accent(context)),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            btn(PengajuanModel.izin, 'Izin'),
            const SizedBox(width: 10),
            btn(PengajuanModel.sakit, 'Sakit'),
            const SizedBox(width: 10),
            btn(PengajuanModel.telat, 'Telat'),
          ]),
        ],
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  final List<_DayState> days;
  const _WeekStrip({required this.days});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      decoration: Ui.card(context, radius: 22),
      child: Row(
        children: [for (final d in days) Expanded(child: _DayCell(day: d))],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final _DayState day;
  const _DayCell({required this.day});

  @override
  Widget build(BuildContext context) {
    Color fill = Colors.transparent;
    Color border = Ui.line(context);
    Widget? child;
    switch (day.kind) {
      case _DayKind.tepat:
        fill = AppColors.primaryGreen;
        border = AppColors.primaryGreen;
        child = const Icon(Icons.check_rounded, color: Colors.white, size: 20);
        break;
      case _DayKind.telat:
        fill = AppColors.redAccent;
        border = AppColors.redAccent;
        child = const Icon(Icons.schedule_rounded,
            color: Colors.white, size: 18);
        break;
      case _DayKind.izin:
        fill = Ui.tint(context, AppColors.blueAccent, .14);
        border = Colors.transparent;
        child = const Icon(Icons.event_note_rounded,
            color: AppColors.blueAccent, size: 18);
        break;
      case _DayKind.absen:
        fill = Ui.tint(context, AppColors.redAccent, .10);
        border = Colors.transparent;
        child = const Icon(Icons.close_rounded,
            color: AppColors.redAccent, size: 18);
        break;
      case _DayKind.hariIni:
        border = AppColors.goldAccent;
        child = const Icon(Icons.more_horiz_rounded,
            color: AppColors.goldAccent, size: 20);
        break;
      case _DayKind.depan:
        break;
    }
    return Column(
      children: [
        Text(day.label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: day.isToday ? FontWeight.w900 : FontWeight.w600,
                color: day.isToday ? Ui.accent(context) : Ui.muted(context))),
        const SizedBox(height: 9),
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: border, width: 1.6),
          ),
          child: child,
        ),
        const SizedBox(height: 7),
        Text(day.time,
            style: TextStyle(
                fontSize: 10, color: Ui.muted(context), fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _MonthCard extends StatelessWidget {
  final _Rekap rekap;
  const _MonthCard({required this.rekap});

  @override
  Widget build(BuildContext context) {
    final pct = (rekap.pctHadir * 100).round();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Ui.card(context, radius: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                    icon: Icons.event_available_rounded,
                    label: 'Hadir',
                    value: rekap.hadir,
                    color: AppColors.primaryGreen),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStat(
                    icon: Icons.verified_rounded,
                    label: 'Tepat waktu',
                    value: rekap.tepat,
                    color: AppColors.tealAccent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStat(
                    icon: Icons.schedule_rounded,
                    label: 'Terlambat',
                    value: rekap.telat,
                    color: AppColors.redAccent),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text('Tingkat kehadiran',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Ui.text(context))),
              const Spacer(),
              Text('$pct%',
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primaryGreen)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: rekap.pctHadir,
              minHeight: 9,
              backgroundColor:
                  Ui.dark(context) ? Colors.white12 : const Color(0xFFE9EEEA),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.primaryGreen),
            ),
          ),
          const SizedBox(height: 8),
          Text('${rekap.hadir} dari ${rekap.hariKerja} hari kerja bulan ini',
              style: TextStyle(fontSize: 11, color: Ui.muted(context))),
          if (rekap.streak > 0) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Ui.tint(context, AppColors.goldAccent, .16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                const Icon(Icons.local_fire_department_rounded,
                    color: Color(0xFFE08A00), size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      'Streak ${rekap.streak} hari kerja berturut-turut. Pertahankan!',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Ui.text(context))),
                ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final Color color;
  const _MiniStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
      decoration: BoxDecoration(
        color: Ui.tint(context, color, .09),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 10),
          TweenAnimationBuilder<int>(
            key: ValueKey(value),
            tween: IntTween(begin: 0, end: value),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('$v',
                style: TextStyle(
                    fontSize: 24,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: Ui.text(context))),
          ),
          const SizedBox(height: 4),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: Ui.muted(context))),
        ],
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  final DateTime date;
  final DateTime wib;
  const _RecentTile({required this.date, required this.wib});

  @override
  Widget build(BuildContext context) {
    final late = Wib.isLate(wib);
    final color = late ? AppColors.redAccent : AppColors.primaryGreen;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: Ui.card(context, radius: 18),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 54,
            decoration: BoxDecoration(
              color: Ui.tint(context, color),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${date.day}',
                    style: TextStyle(
                        fontSize: 19,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        color: color)),
                Text(Ui.bulanSingkat(date.month).toUpperCase(),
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
                Text(Wib.hariPanjang[date.weekday - 1],
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Ui.text(context))),
                const SizedBox(height: 3),
                Text('Absen masuk · ${Wib.hhmm(wib)} WIB',
                    style: TextStyle(fontSize: 11, color: Ui.muted(context))),
              ],
            ),
          ),
          StatusPill(
            label: late ? '+${Wib.lateMinutes(wib)} MNT' : 'TEPAT',
            color: color,
            icon: late ? Icons.schedule_rounded : Icons.check_rounded,
          ),
        ],
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard();

  @override
  Widget build(BuildContext context) {
    final dark = Ui.dark(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF302A18) : const Color(0xFFFFF6E3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.goldAccent.withValues(alpha: .28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lightbulb_outline_rounded,
                  color: Color(0xFF9A7620), size: 21),
              const SizedBox(width: 9),
              Text('Cara Absen',
                  style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                      color: Ui.text(context))),
            ],
          ),
          const SizedBox(height: 12),
          const _GuideStep(
              no: '1', text: 'Ketuk tombol Scan di tengah menu bawah.'),
          const _GuideStep(
              no: '2',
              text: 'Arahkan kamera ke QR yang ditampilkan pembimbing.'),
          const _GuideStep(
              no: '3',
              text: 'Tunggu notifikasi berhasil. Absen hanya sekali per hari.'),
        ],
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  final String no;
  final String text;
  const _GuideStep({required this.no, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: AppColors.goldAccent.withValues(alpha: .25),
                  shape: BoxShape.circle),
              child: Text(no,
                  style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF8A6A12))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 11.5, height: 1.45, color: Ui.muted(context))),
            ),
          ],
        ),
      );
}
