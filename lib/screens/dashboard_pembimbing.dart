import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/absensi_config.dart';
import '../models/pengajuan_model.dart';
import '../services/pengajuan_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/logout_dialog.dart';
import '../widgets/ui_kit.dart';
import '../widgets/weekly_trend_chart.dart';
import 'generate_qr_screen.dart';
import 'history_screen.dart';
import 'pengajuan_admin_screen.dart';
import 'pengajuan_screen.dart';
import 'settings_screen.dart';
import 'tambah_pkl_screen.dart';

/// Indeks tab pada [MainShell] (dipakai untuk berpindah tab dari dashboard).
class ShellTab {
  static const dashboard = 0;
  static const peserta = 1;
  static const laporan = 3;
  static const pengaturan = 4;
}

// ===================== MODEL RINGAN =====================

class _Peserta {
  final String uid;
  final String nama;
  final String sekolah;
  final String jurusan;
  final String? foto;
  _Peserta(this.uid, this.nama, this.sekolah, this.jurusan, this.foto);

  String get sub => [
        if (sekolah.isNotEmpty && sekolah != '-') sekolah,
        if (jurusan.isNotEmpty) jurusan,
      ].join(' • ');
}

class _Absen {
  final String uid;
  final String nama;
  final DateTime wib; // wall-clock WIB
  _Absen(this.uid, this.nama, this.wib);
}

class _Rank {
  final _Peserta p;
  final int hadir;
  final int tepat;
  _Rank(this.p, this.hadir, this.tepat);
}

class _SekolahStat {
  final String nama;
  final int total;
  final int hadir;
  _SekolahStat(this.nama, this.total, this.hadir);
}

class _SesiInfo {
  final String label;
  final Color color;
  final bool started;
  const _SesiInfo(this.label, this.color, this.started);

  static _SesiInfo of(DateTime now) {
    if (now.weekday > 5) {
      return const _SesiInfo('Akhir pekan', Color(0xFFB0B8C4), false);
    }
    final t = Wib.timeOfDay(now);
    if (t < AbsensiConfig.sesiMulai) {
      return const _SesiInfo('Sesi belum dibuka', AppColors.goldAccent, false);
    }
    if (t <= AbsensiConfig.sesiSelesai) {
      return const _SesiInfo('Sesi sedang berlangsung', AppColors.mintGreen, true);
    }
    return const _SesiInfo('Sesi ditutup', Color(0xFFFF9C8F), true);
  }
}

/// Seluruh angka yang ditampilkan dashboard, dihitung sekali per update data.
class _Dash {
  final Map<String, _Peserta> peserta;
  final DateTime now;
  final _SesiInfo sesi;
  final int total, hadir, tepat, telat, belum;
  final List<_Peserta> belumList;
  final List<_Absen> recent;
  final List<int?> weekValues;
  final int highlight;
  final double avgPct;
  final List<_Rank> ranking;
  final List<_SekolahStat> sekolah;
  final int izin;
  final List<PengajuanModel> pending;
  final Map<String, PengajuanModel> telatInfo;

  _Dash({
    required this.peserta,
    required this.now,
    required this.sesi,
    required this.total,
    required this.hadir,
    required this.tepat,
    required this.telat,
    required this.belum,
    required this.belumList,
    required this.recent,
    required this.weekValues,
    required this.highlight,
    required this.avgPct,
    required this.ranking,
    required this.sekolah,
    required this.izin,
    required this.pending,
    required this.telatInfo,
  });

  double get pctHadir => total == 0 ? 0.0 : hadir / total;
  double get pctTepat => total == 0 ? 0.0 : tepat / total * 100;

  /// Jumlah hal yang perlu perhatian pembimbing (untuk titik di lonceng).
  int get alerts => telat + pending.length + (sesi.started ? belum : 0);
}

// ===================== DASHBOARD =====================

class DashboardPembimbing extends StatefulWidget {
  /// Dipanggil saat dashboard ingin pindah tab (Peserta / Laporan / dst).
  final ValueChanged<int>? onSelectTab;
  const DashboardPembimbing({super.key, this.onSelectTab});
  @override
  State<DashboardPembimbing> createState() => _DashboardPembimbingState();
}

class _DashboardPembimbingState extends State<DashboardPembimbing> {
  final _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  int _weekOffset = 0; // 0 = minggu ini, 1 = minggu lalu
  DateTime _now = Wib.now();
  Timer? _ticker;

  late Stream<QuerySnapshot<Map<String, dynamic>>> _usersStream;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _absenStream;
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _meStream;
  late Stream<List<PengajuanModel>> _pengStream;

  @override
  void initState() {
    super.initState();
    _initStreams();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = Wib.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _initStreams() {
    final nowWib = Wib.now();
    final monday =
        Wib.dateOnly(nowWib).subtract(Duration(days: nowWib.weekday - 1));
    final lastMonday = monday.subtract(const Duration(days: 7));
    _usersStream = FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'pkl')
        .snapshots();
    _absenStream = FirebaseFirestore.instance
        .collection('attendance')
        .where('timestamp',
            isGreaterThanOrEqualTo: Wib.startOfDayInstant(lastMonday))
        .snapshots();
    _pengStream = PengajuanService().streamSemua();
    _meStream = _uid.isEmpty
        ? const Stream.empty()
        : FirebaseFirestore.instance.collection('users').doc(_uid).snapshots();
  }

  void _goTab(int i) {
    if (widget.onSelectTab != null) {
      widget.onSelectTab!(i);
    } else if (i == ShellTab.pengaturan) {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => const SettingsScreen(staff: true)));
    }
  }

  void _openQr() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const GenerateQrScreen()));

  void _openPengajuan() => Navigator.push(context,
      MaterialPageRoute(builder: (_) => const PengajuanAdminScreen()));

  void _openTambah() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const TambahPklScreen()));

  DateTime? _parseTs(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  // ---------- Perhitungan ----------

  _Dash _compute(QuerySnapshot<Map<String, dynamic>>? userSnap,
      QuerySnapshot<Map<String, dynamic>>? absSnap, List<PengajuanModel> peng) {
    final peserta = <String, _Peserta>{};
    for (final d in userSnap?.docs ??
        const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
      final m = d.data();
      final foto = m['photoUrl'];
      peserta[d.id] = _Peserta(
        d.id,
        (m['nama'] ?? m['name'] ?? '-').toString(),
        (m['asalSekolah'] ?? '-').toString(),
        (m['jurusan'] ?? '').toString(),
        (foto is String && foto.isNotEmpty) ? foto : null,
      );
    }

    final absen = <_Absen>[];
    for (final d in absSnap?.docs ??
        const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
      final m = d.data();
      // timestamp null = penulisan lokal yang belum disinkronkan.
      final t = _parseTs(m['timestamp']) ?? DateTime.now();
      absen.add(_Absen(
        (m['uidPkl'] ?? '').toString(),
        (m['namaPkl'] ?? m['nama'] ?? '-').toString(),
        Wib.from(t),
      ));
    }
    absen.sort((a, b) => b.wib.compareTo(a.wib));

    final nowWib = _now;
    final today = Wib.dateOnly(nowWib);
    final total = peserta.length;

    // Hari ini: satu absen per peserta (yang paling awal).
    final todayFirst = <String, _Absen>{};
    for (final a in absen) {
      if (Wib.dateOnly(a.wib) == today && peserta.containsKey(a.uid)) {
        final cur = todayFirst[a.uid];
        if (cur == null || a.wib.isBefore(cur.wib)) todayFirst[a.uid] = a;
      }
    }
    final hadir = todayFirst.length;
    final tepat = todayFirst.values.where((a) => !Wib.isLate(a.wib)).length;
    final telat = hadir - tepat;
    // Pengajuan yang sudah disetujui untuk hari ini.
    final todayKey = PengajuanModel.key(today);
    final izinUids = <String>{};
    final telatInfo = <String, PengajuanModel>{};
    for (final p in peng) {
      if (!p.disetujui ||
          p.tanggal != todayKey ||
          !peserta.containsKey(p.uidPkl)) {
        continue;
      }
      if (p.isIzinAtauSakit) {
        if (!todayFirst.containsKey(p.uidPkl)) izinUids.add(p.uidPkl);
      } else {
        telatInfo[p.uidPkl] = p;
      }
    }
    final pending = peng.where((p) => p.menunggu).toList();
    final belum =
        (total - hadir - izinUids.length).clamp(0, total).toInt();

    final belumList = peserta.values
        .where((p) =>
            !todayFirst.containsKey(p.uid) && !izinUids.contains(p.uid))
        .toList()
      ..sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));

    // Tren mingguan.
    final monday = today
        .subtract(Duration(days: nowWib.weekday - 1 + 7 * _weekOffset));
    final values = <int?>[];
    for (var i = 0; i < 5; i++) {
      final day = monday.add(Duration(days: i));
      if (day.isAfter(today)) {
        values.add(null);
        continue;
      }
      final uids = absen
          .where((a) =>
              Wib.dateOnly(a.wib) == day && peserta.containsKey(a.uid))
          .map((a) => a.uid)
          .toSet();
      values.add(uids.length);
    }
    final known = values.whereType<int>().toList();
    final avgPct = (total == 0 || known.isEmpty)
        ? 0.0
        : known.map((v) => v / total * 100).reduce((a, b) => a + b) /
            known.length;
    final highlight =
        _weekOffset == 0 ? (nowWib.weekday - 1).clamp(0, 4).toInt() : 4;

    // Peringkat kedisiplinan minggu ini.
    final weekStart = today.subtract(Duration(days: nowWib.weekday - 1));
    final perUid = <String, Map<DateTime, _Absen>>{};
    for (final a in absen) {
      if (!peserta.containsKey(a.uid)) continue;
      final d = Wib.dateOnly(a.wib);
      if (d.isBefore(weekStart) || d.isAfter(today)) continue;
      final m = perUid.putIfAbsent(a.uid, () => <DateTime, _Absen>{});
      final cur = m[d];
      if (cur == null || a.wib.isBefore(cur.wib)) m[d] = a;
    }
    final ranking = perUid.entries
        .map((e) => _Rank(
              peserta[e.key]!,
              e.value.length,
              e.value.values.where((a) => !Wib.isLate(a.wib)).length,
            ))
        .toList()
      ..sort((a, b) {
        final t = b.tepat.compareTo(a.tepat);
        if (t != 0) return t;
        final h = b.hadir.compareTo(a.hadir);
        if (h != 0) return h;
        return a.p.nama.toLowerCase().compareTo(b.p.nama.toLowerCase());
      });

    // Rekap per sekolah.
    final sek = <String, List<int>>{};
    for (final p in peserta.values) {
      final k = (p.sekolah.isEmpty || p.sekolah == '-') ? 'Lainnya' : p.sekolah;
      final v = sek.putIfAbsent(k, () => [0, 0]);
      v[0]++;
      if (todayFirst.containsKey(p.uid)) v[1]++;
    }
    final sekolah = sek.entries
        .map((e) => _SekolahStat(e.key, e.value[0], e.value[1]))
        .toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    return _Dash(
      peserta: peserta,
      now: nowWib,
      sesi: _SesiInfo.of(nowWib),
      total: total,
      hadir: hadir,
      tepat: tepat,
      telat: telat,
      belum: belum,
      belumList: belumList,
      recent: absen.take(5).toList(),
      weekValues: values,
      highlight: highlight,
      avgPct: avgPct,
      ranking: ranking.take(3).toList(),
      sekolah: sekolah.take(4).toList(),
      izin: izinUids.length,
      pending: pending,
      telatInfo: telatInfo,
    );
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _meStream,
        builder: (context, meSnap) {
          final me = meSnap.data?.data() ?? {};
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _usersStream,
            builder: (context, userSnap) =>
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _absenStream,
              builder: (context, absSnap) =>
                  StreamBuilder<List<PengajuanModel>>(
                stream: _pengStream,
                builder: (context, pengSnap) => _page(me, userSnap, absSnap,
                    pengSnap.data ?? const <PengajuanModel>[]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _page(
    Map<String, dynamic> me,
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> userSnap,
    AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> absSnap,
    List<PengajuanModel> peng,
  ) {
    final name = (me['nama'] ?? me['name'] ?? 'Pembimbing').toString();
    final photoRaw = me['photoUrl'];
    final photo = (photoRaw is String && photoRaw.isNotEmpty) ? photoRaw : null;
    final role = (me['role'] ?? '').toString().toLowerCase();
    final jabatan = (me['jabatan'] ?? '').toString().trim();
    final chip = jabatan.isNotEmpty
        ? jabatan
        : (role == 'admin' ? 'Administrator' : 'Pembimbing Utama');

    final loading = (userSnap.connectionState == ConnectionState.waiting &&
            !userSnap.hasData) ||
        (absSnap.connectionState == ConnectionState.waiting &&
            !absSnap.hasData);
    final error = userSnap.hasError || absSnap.hasError;
    final _Dash? d =
        (!loading && !error) ? _compute(userSnap.data, absSnap.data, peng) : null;

    return Column(
      children: [
        _TopBar(
          name: name,
          photoUrl: photo,
          alerts: d?.alerts ?? 0,
          onBell: () => _showNotifications(d),
          onSettings: () => _goTab(ShellTab.pengaturan),
          onHistory: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const HistoryScreen())),
          onLogout: () => showLogoutFlow(context),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primaryGreen,
            onRefresh: () async {
              setState(() {
                _now = Wib.now();
                _initStreams();
              });
              await Future.delayed(const Duration(milliseconds: 400));
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
              children: [
                _HeroCard(
                  name: name,
                  photoUrl: photo,
                  roleLabel: chip,
                  now: _now,
                  dash: d,
                ),
                const SizedBox(height: 18),
                if (d != null)
                  ..._sections(d)
                else if (error)
                  StateCard(
                    icon: Icons.cloud_off_outlined,
                    title: 'Data belum dapat dimuat',
                    message:
                        'Periksa koneksi internet dan aturan akses Firestore.',
                    actionLabel: 'Coba Lagi',
                    onAction: () => setState(_initStreams),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primaryGreen),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _sections(_Dash d) {
    return [
      SectionHeader(
        title: 'Ringkasan Hari Ini',
        subtitle: 'Update ${Wib.hhmm(d.now)} WIB',
      ),
      const SizedBox(height: 12),
      _buildStats(d),
      const SizedBox(height: 14),
      _CompositionCard(d: d),
      const SizedBox(height: 22),
      _buildQuickActions(),
      const SizedBox(height: 24),
      SectionHeader(
        title: 'Pengajuan Peserta',
        subtitle: 'Izin, sakit & pemberitahuan telat',
        badge: d.pending.isNotEmpty
            ? StatusPill(
                label: '${d.pending.length} BARU', color: AppColors.goldAccent)
            : null,
        actionLabel: 'Kelola',
        onAction: _openPengajuan,
      ),
      const SizedBox(height: 12),
      _buildPengajuan(d),
      const SizedBox(height: 24),
      SectionHeader(
        title: 'Belum Absen Hari Ini',
        subtitle: d.sesi.started
            ? 'Peserta yang belum scan QR'
            : 'Daftar akan terisi saat sesi dibuka',
        badge: d.belum > 0
            ? StatusPill(label: '${d.belum} ORANG', color: AppColors.goldAccent)
            : null,
        actionLabel: 'Laporan',
        onAction: () => _goTab(ShellTab.laporan),
      ),
      const SizedBox(height: 12),
      _buildBelumAbsen(d),
      const SizedBox(height: 24),
      SectionHeader(
        title: 'Presensi Terbaru',
        badge: Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
              color: AppColors.primaryGreen, shape: BoxShape.circle),
        ),
        actionLabel: 'Lihat Semua',
        onAction: () => _goTab(ShellTab.laporan),
      ),
      const SizedBox(height: 12),
      if (d.recent.isEmpty)
        const StateCard(
          icon: Icons.inbox_outlined,
          title: 'Belum ada presensi',
          message: 'Aktivitas absensi akan muncul di sini.',
        )
      else
        for (final a in d.recent)
          _RecentTile(absen: a, peserta: d.peserta[a.uid]),
      const SizedBox(height: 14),
      _buildTrend(d),
      if (d.ranking.isNotEmpty) ...[
        const SizedBox(height: 24),
        const SectionHeader(
            title: 'Peserta Terdisiplin',
            subtitle: 'Peringkat kehadiran minggu ini'),
        const SizedBox(height: 12),
        _RankCard(ranking: d.ranking),
      ],
      if (d.sekolah.isNotEmpty) ...[
        const SizedBox(height: 24),
        const SectionHeader(
            title: 'Asal Sekolah', subtitle: 'Kehadiran hari ini per sekolah'),
        const SizedBox(height: 12),
        _SekolahCard(list: d.sekolah),
      ],
      const SizedBox(height: 24),
      const _RulesCard(),
    ];
  }

  Widget _buildStats(_Dash d) {
    final t = d.total;
    Widget tile(IconData icon, Color color, String label, int v, String sub,
            {bool pct = true}) =>
        Expanded(
          child: _StatTile(
            icon: icon,
            color: color,
            label: label,
            value: v,
            sub: sub,
            fraction: t == 0 ? 0.0 : v / t,
            showPct: pct,
          ),
        );
    return Column(
      children: [
        Row(children: [
          tile(Icons.groups_rounded, AppColors.blueAccent, 'Total Peserta', t,
              'terdaftar PKL',
              pct: false),
          const SizedBox(width: 12),
          tile(Icons.check_circle_rounded, AppColors.primaryGreen, 'Tepat Waktu',
              d.tepat, '${d.pctTepat.toStringAsFixed(0)}% dari peserta'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          tile(Icons.schedule_rounded, AppColors.redAccent, 'Terlambat', d.telat,
              'lewat 08:20 WIB'),
          const SizedBox(width: 12),
          tile(Icons.hourglass_bottom_rounded, const Color(0xFFB8860B),
              'Belum Absen', d.belum, 'menunggu scan'),
        ]),
      ],
    );
  }

  Widget _buildQuickActions() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Ui.card(context, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.goldAccent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.bolt_rounded,
                  color: AppColors.ink, size: 22),
            ),
            const SizedBox(width: 12),
            Text('Aksi Cepat',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Ui.text(context))),
          ]),
          const SizedBox(height: 14),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _openQr,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [AppColors.ink, AppColors.forestGreen],
                  ),
                  border: Border.all(
                      color: AppColors.goldAccent.withValues(alpha: .6)),
                ),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.qr_code_2_rounded,
                        color: Colors.white, size: 25),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Buka QR Absensi Masuk',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 2),
                        Text(AbsensiConfig.sesiLabel(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.mintGreen, fontSize: 11.5)),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded,
                      color: AppColors.goldAccent, size: 24),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: _ActionTile(
                icon: Icons.person_add_alt_1_rounded,
                label: 'Tambah\nPeserta',
                color: AppColors.blueAccent,
                onTap: _openTambah,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionTile(
                icon: Icons.groups_2_rounded,
                label: 'Data\nPeserta',
                color: AppColors.purpleAccent,
                onTap: () => _goTab(ShellTab.peserta),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionTile(
                icon: Icons.event_note_rounded,
                label: 'Izin &\nTelat',
                color: AppColors.goldAccent,
                onTap: _openPengajuan,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionTile(
                icon: Icons.print_rounded,
                label: 'Cetak\nLaporan',
                color: AppColors.tealAccent,
                onTap: () => _goTab(ShellTab.laporan),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildPengajuan(_Dash d) {
    if (d.pending.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: Ui.card(context, radius: 20),
        child: Row(children: [
          Icon(Icons.inbox_outlined, color: Ui.muted(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
                d.izin > 0
                    ? 'Tidak ada pengajuan menunggu. ${d.izin} peserta izin/sakit hari ini.'
                    : 'Tidak ada pengajuan yang menunggu persetujuan.',
                style: TextStyle(
                    fontSize: 12.5, height: 1.4, color: Ui.muted(context))),
          ),
        ]),
      );
    }
    final shown = d.pending.take(3).toList();
    final rest = d.pending.length - shown.length;
    return Column(
      children: [
        for (final p in shown)
          _PendingTile(
            p: p,
            onSetuju: () => putuskanPengajuan(context, p, true),
            onTolak: () => putuskanPengajuan(context, p, false),
          ),
        if (rest > 0)
          TextButton(
            onPressed: _openPengajuan,
            child: Text('+$rest pengajuan lainnya · Lihat semua'),
          ),
      ],
    );
  }

  Widget _buildBelumAbsen(_Dash d) {
    if (d.total == 0) {
      return StateCard(
        icon: Icons.group_add_outlined,
        title: 'Belum ada peserta',
        message: 'Tambahkan peserta PKL supaya absensi bisa dipantau di sini.',
        actionLabel: 'Tambah Peserta',
        onAction: _openTambah,
      );
    }
    if (d.belum == 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Ui.tint(context, AppColors.primaryGreen, .10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: AppColors.primaryGreen.withValues(alpha: .25)),
        ),
        child: Row(children: [
          const Icon(Icons.celebration_rounded,
              color: AppColors.primaryGreen, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Luar biasa! Seluruh peserta sudah absen hari ini.',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    height: 1.4,
                    color: Ui.text(context))),
          ),
        ]),
      );
    }

    final shown = d.belumList.take(5).toList();
    final rest = d.belumList.length - shown.length;
    final rows = <Widget>[];
    for (var i = 0; i < shown.length; i++) {
      if (i > 0) {
        rows.add(Divider(height: 1, indent: 66, color: Ui.line(context)));
      }
      rows.add(_PersonRow(p: shown[i], telat: d.telatInfo[shown[i].uid]));
    }
    if (rest > 0) {
      rows.add(Divider(height: 1, color: Ui.line(context)));
      rows.add(InkWell(
        onTap: () => _goTab(ShellTab.laporan),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Center(
            child: Text('+$rest peserta lainnya · Lihat di Laporan',
                style: TextStyle(
                    color: Ui.accent(context),
                    fontWeight: FontWeight.w800,
                    fontSize: 12)),
          ),
        ),
      ));
    }
    return Column(
      children: [
        Container(
          decoration: Ui.card(context, radius: 20),
          clipBehavior: Clip.antiAlias,
          child: Column(children: rows),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _salinPengingat(d),
            icon: const Icon(Icons.copy_all_rounded, size: 18),
            label: const Text('Salin Pesan Pengingat (WhatsApp)'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Ui.accent(context),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }

  void _salinPengingat(_Dash d) {
    final b = StringBuffer(
        'Pengingat Absensi HadirGo\n${Wib.tanggalPanjang(d.now)}\n\n'
        'Peserta berikut belum absen hari ini:\n');
    for (var i = 0; i < d.belumList.length; i++) {
      b.writeln('${i + 1}. ${d.belumList[i].nama}');
    }
    b.write('\nMohon segera scan QR absensi dari pembimbing. Terima kasih.');
    Clipboard.setData(ClipboardData(text: b.toString()));
    AppSnackbar.success(context, 'Pesan pengingat disalin. Tinggal tempel di grup.',
        title: 'Berhasil Disalin');
  }

  Widget _buildTrend(_Dash d) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: Ui.card(context, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tren Kehadiran Mingguan',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Ui.text(context))),
                    const SizedBox(height: 2),
                    Text('Rata-rata ${d.avgPct.toStringAsFixed(1)}% hadir',
                        style: TextStyle(
                            fontSize: 12, color: Ui.muted(context))),
                  ],
                ),
              ),
              PopupMenuButton<int>(
                initialValue: _weekOffset,
                onSelected: (v) => setState(() => _weekOffset = v),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 0, child: Text('Minggu Ini')),
                  PopupMenuItem(value: 1, child: Text('Minggu Lalu')),
                ],
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Ui.accentBg(context),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(_weekOffset == 0 ? 'Minggu Ini' : 'Minggu Lalu',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Ui.accent(context))),
                    Icon(Icons.keyboard_arrow_down_rounded,
                        size: 18, color: Ui.accent(context)),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          WeeklyTrendChart(
            labels: const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum'],
            values: d.weekValues,
            highlightIndex: d.highlight,
          ),
        ],
      ),
    );
  }

  void _showNotifications(_Dash? d) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Ui.surface(context),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Notifikasi',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Ui.text(context))),
            const SizedBox(height: 14),
            if (d == null)
              const _NotifTile(
                icon: Icons.sync_rounded,
                color: AppColors.blueAccent,
                text: 'Data masih dimuat. Coba lagi sebentar lagi.',
              )
            else ...[
              _NotifTile(
                icon: Icons.access_time_filled_rounded,
                color: AppColors.blueAccent,
                text: '${d.sesi.label} · ${AbsensiConfig.sesiLabel()}',
              ),
              if (d.pending.isNotEmpty) ...[
                const SizedBox(height: 10),
                _NotifTile(
                  icon: Icons.event_note_rounded,
                  color: AppColors.goldAccent,
                  text: '${d.pending.length} pengajuan izin/sakit/telat menunggu persetujuan.',
                ),
              ],
              const SizedBox(height: 10),
              _NotifTile(
                icon: Icons.schedule_rounded,
                color: AppColors.redAccent,
                text: d.telat == 0
                    ? 'Belum ada peserta yang terlambat hari ini.'
                    : '${d.telat} peserta terlambat masuk hari ini.',
              ),
              const SizedBox(height: 10),
              _NotifTile(
                icon: Icons.person_off_outlined,
                color: const Color(0xFFB8860B),
                text: d.belum == 0
                    ? 'Seluruh peserta sudah absen.'
                    : '${d.belum} peserta belum absen.',
              ),
              const SizedBox(height: 10),
              _NotifTile(
                icon: Icons.check_circle_outline_rounded,
                color: AppColors.primaryGreen,
                text: '${d.hadir} dari ${d.total} peserta sudah hadir.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ===================== KOMPONEN =====================

class _TopBar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final int alerts;
  final VoidCallback onBell;
  final VoidCallback onSettings;
  final VoidCallback onHistory;
  final VoidCallback onLogout;
  const _TopBar({
    required this.name,
    required this.photoUrl,
    required this.alerts,
    required this.onBell,
    required this.onSettings,
    required this.onHistory,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final gold =
        Ui.dark(context) ? AppColors.goldAccent : const Color(0xFF9A7620);
    return Container(
      decoration: BoxDecoration(
        color: Ui.surface(context),
        border: Border(bottom: BorderSide(color: Ui.line(context))),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.ink, AppColors.forestGreen],
                ),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: AppColors.goldAccent.withValues(alpha: .7)),
              ),
              child: const Icon(Icons.admin_panel_settings_rounded,
                  color: AppColors.goldAccent, size: 25),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('HADIRGO UNJANI',
                      style: TextStyle(
                          color: gold,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1)),
                  Text('Panel Pembimbing',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Ui.text(context),
                          height: 1.15)),
                ],
              ),
            ),
            Stack(
              children: [
                IconButton(
                  tooltip: 'Notifikasi',
                  onPressed: onBell,
                  icon: Icon(Icons.notifications_none_rounded,
                      size: 27, color: Ui.text(context)),
                ),
                if (alerts > 0)
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.redAccent,
                        shape: BoxShape.circle,
                        border:
                            Border.all(color: Ui.surface(context), width: 1.6),
                      ),
                    ),
                  ),
              ],
            ),
            PopupMenuButton<String>(
              tooltip: 'Akun',
              offset: const Offset(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              onSelected: (v) {
                if (v == 'settings') onSettings();
                if (v == 'history') onHistory();
                if (v == 'logout') onLogout();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'settings',
                    child: ListTile(
                        dense: true,
                        leading: Icon(Icons.settings_outlined),
                        title: Text('Pengaturan'))),
                PopupMenuItem(
                    value: 'history',
                    child: ListTile(
                        dense: true,
                        leading: Icon(Icons.history_rounded),
                        title: Text('Riwayat Absensi Saya'))),
                PopupMenuItem(
                    value: 'logout',
                    child: ListTile(
                        dense: true,
                        leading: Icon(Icons.logout_rounded,
                            color: AppColors.redAccent),
                        title: Text('Keluar'))),
              ],
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: InitialsAvatar(
                  name: name,
                  photoUrl: photoUrl,
                  size: 40,
                  background: AppColors.forestGreen,
                  foreground: Colors.white,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final String roleLabel;
  final DateTime now;
  final _Dash? dash;
  const _HeroCard({
    required this.name,
    required this.photoUrl,
    required this.roleLabel,
    required this.now,
    required this.dash,
  });

  @override
  Widget build(BuildContext context) {
    final d = dash;
    final sesi = d?.sesi ?? _SesiInfo.of(now);
    final pct = d == null ? '--' : '${(d.pctHadir * 100).round()}%';
    final hadirText = d == null ? '-' : '${d.hadir}/${d.total}';

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.ink, Color(0xFF0A3B24), AppColors.forestGreen],
          stops: [0, .55, 1],
        ),
        border: Border.all(color: AppColors.goldAccent.withValues(alpha: .35)),
        boxShadow: AppShadow.lifted,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -44,
            top: -44,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: AppColors.goldAccent.withValues(alpha: .18),
                    width: 1.5),
              ),
            ),
          ),
          Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                          colors: [AppColors.goldAccent, Color(0xFFF3DC9A)]),
                    ),
                    child: InitialsAvatar(
                      name: name,
                      photoUrl: photoUrl,
                      size: 54,
                      background: AppColors.forestGreen,
                      foreground: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${Ui.greeting(now).toUpperCase()},',
                            style: const TextStyle(
                                color: AppColors.goldAccent,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1)),
                        const SizedBox(height: 2),
                        Text(name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                height: 1.15)),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.goldAccent.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.verified_user_outlined,
                                size: 13, color: AppColors.goldAccent),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(roleLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: AppColors.goldAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.calendar_today_outlined,
                              size: 15, color: Colors.white70),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(Wib.tanggalPanjang(now),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ]),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .28),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            CircleAvatar(radius: 4, backgroundColor: sesi.color),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(sesi.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _Ring(
                    value: d?.pctHadir ?? 0,
                    center: pct,
                    caption: 'hadir',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(height: 1, color: Colors.white.withValues(alpha: .12)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                      child: _HeroInfo(
                          label: 'Sesi pagi', value: '07:30 - 09:00')),
                  Expanded(
                      child: _HeroInfo(label: 'Batas tepat', value: '08:20')),
                  Expanded(
                      child: _HeroInfo(label: 'Hadir hari ini', value: hadirText)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroInfo extends StatelessWidget {
  final String label;
  final String value;
  const _HeroInfo({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(color: Colors.white60, fontSize: 10)),
        ],
      );
}

class _Ring extends StatelessWidget {
  final double value;
  final String center;
  final String caption;
  const _Ring(
      {required this.value, required this.center, required this.caption});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      height: 92,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: value),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => CustomPaint(
              size: const Size(92, 92),
              painter: _RingPainter(v),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      height: 1.1,
                      fontWeight: FontWeight.w900)),
              Text(caption,
                  style: const TextStyle(color: Colors.white60, fontSize: 10)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  _RingPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: .14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    final v = value.clamp(0.0, 1.0).toDouble();
    if (v <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * v,
      false,
      Paint()
        ..color = AppColors.goldAccent
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value;
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final int value;
  final String sub;
  final double fraction;
  final bool showPct;
  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.sub,
    required this.fraction,
    this.showPct = true,
  });

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: Ui.card(context, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Ui.tint(context, color),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const Spacer(),
              if (showPct)
                Text('${(f * 100).round()}%',
                    style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<int>(
            key: ValueKey(value),
            tween: IntTween(begin: 0, end: value),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('$v',
                style: TextStyle(
                    fontSize: 32,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: color)),
          ),
          const SizedBox(height: 6),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Ui.text(context))),
          const SizedBox(height: 2),
          Text(sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: Ui.muted(context))),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: f,
              minHeight: 5,
              backgroundColor: Ui.tint(context, color, .12),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompositionCard extends StatelessWidget {
  final _Dash d;
  const _CompositionCard({required this.d});

  @override
  Widget build(BuildContext context) {
    if (d.total == 0) return const SizedBox.shrink();
    const gold = Color(0xFFD6AD45);
    final segs = <MapEntry<int, Color>>[
      MapEntry(d.tepat, AppColors.primaryGreen),
      MapEntry(d.telat, AppColors.redAccent),
      MapEntry(d.izin, AppColors.blueAccent),
      MapEntry(d.belum, gold),
    ].where((e) => e.key > 0).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Ui.card(context, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Komposisi Kehadiran',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: Ui.text(context))),
              const Spacer(),
              Text('${d.hadir} dari ${d.total} hadir',
                  style: TextStyle(fontSize: 11, color: Ui.muted(context))),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  for (final s in segs)
                    Expanded(
                      flex: s.key,
                      child: Container(color: s.value),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _LegendDot(
                  color: AppColors.primaryGreen,
                  label: 'Tepat ${d.tepat}'),
              _LegendDot(
                  color: AppColors.redAccent, label: 'Terlambat ${d.telat}'),
              if (d.izin > 0)
                _LegendDot(
                    color: AppColors.blueAccent, label: 'Izin/Sakit ${d.izin}'),
              _LegendDot(color: gold, label: 'Belum ${d.belum}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Ui.muted(context))),
        ],
      );
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: Ui.tint(context, color, .09),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Ui.tint(context, color, .16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(height: 8),
                Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 11.5,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: Ui.text(context))),
              ],
            ),
          ),
        ),
      );
}

class _PersonRow extends StatelessWidget {
  final _Peserta p;
  final PengajuanModel? telat;
  const _PersonRow({required this.p, this.telat});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          InitialsAvatar(name: p.nama, photoUrl: p.foto, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Ui.text(context))),
                if (p.sub.isNotEmpty)
                  Text(p.sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11, color: Ui.muted(context))),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (telat != null)
            StatusPill(
                label: 'TELAT ±${telat!.jam}',
                color: AppColors.blueAccent,
                icon: Icons.schedule_rounded)
          else
            const StatusPill(
                label: 'BELUM',
                color: Color(0xFFB8860B),
                icon: Icons.hourglass_bottom_rounded),
        ],
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  final _Absen absen;
  final _Peserta? peserta;
  const _RecentTile({required this.absen, required this.peserta});

  @override
  Widget build(BuildContext context) {
    final late = Wib.isLate(absen.wib);
    final nama = peserta?.nama ?? absen.nama;
    final sub = peserta?.sub ?? '';
    final color = late ? AppColors.redAccent : AppColors.primaryGreen;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: Ui.card(context, radius: 20),
      child: Row(children: [
        InitialsAvatar(name: nama, photoUrl: peserta?.foto, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Ui.text(context))),
              if (sub.isNotEmpty)
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Ui.muted(context))),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${Wib.hhmm(absen.wib)} WIB',
                style: TextStyle(
                    color: color, fontSize: 13.5, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            StatusPill(
              label: late ? '+${Wib.lateMinutes(absen.wib)} MNT' : 'TEPAT',
              color: color,
            ),
          ],
        ),
      ]),
    );
  }
}

class _RankCard extends StatelessWidget {
  final List<_Rank> ranking;
  const _RankCard({required this.ranking});

  static const _medal = [
    Color(0xFFD6AD45), // emas
    Color(0xFF9AA5B1), // perak
    Color(0xFFB87333), // perunggu
  ];

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < ranking.length; i++) {
      final r = ranking[i];
      if (i > 0) {
        rows.add(Divider(height: 1, indent: 66, color: Ui.line(context)));
      }
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: _medal[i], shape: BoxShape.circle),
              child: Text('${i + 1}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 12),
            InitialsAvatar(name: r.p.nama, photoUrl: r.p.foto, size: 40),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.p.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Ui.text(context))),
                  Text('${r.hadir} hari hadir',
                      style: TextStyle(
                          fontSize: 11, color: Ui.muted(context))),
                ],
              ),
            ),
            StatusPill(
                label: '${r.tepat}x TEPAT',
                color: AppColors.primaryGreen,
                icon: Icons.check_rounded),
          ],
        ),
      ));
    }
    return Container(
      decoration: Ui.card(context, radius: 20),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }
}

class _SekolahCard extends StatelessWidget {
  final List<_SekolahStat> list;
  const _SekolahCard({required this.list});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Ui.card(context, radius: 20),
      child: Column(
        children: [
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(list[i].nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Ui.text(context))),
                ),
                Text('${list[i].hadir}/${list[i].total} hadir',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Ui.muted(context))),
              ],
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: list[i].total == 0
                    ? 0.0
                    : (list[i].hadir / list[i].total).clamp(0.0, 1.0).toDouble(),
                minHeight: 7,
                backgroundColor:
                    Ui.dark(context) ? Colors.white12 : const Color(0xFFE9EEEA),
                valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.primaryGreen),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard();

  @override
  Widget build(BuildContext context) {
    final dark = Ui.dark(context);
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 16, color: const Color(0xFF9A7620)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text,
                    style: TextStyle(
                        fontSize: 11.5, height: 1.45, color: Ui.muted(context))),
              ),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 7),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF302A18) : const Color(0xFFFFF6E3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.goldAccent.withValues(alpha: .28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.rule_rounded, color: Color(0xFF9A7620), size: 21),
            const SizedBox(width: 9),
            Text('Aturan Sesi Absensi',
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: Ui.text(context))),
          ]),
          const SizedBox(height: 12),
          line(Icons.wb_sunny_outlined,
              '${AbsensiConfig.sesiLabel()}. QR dibuat dari tombol QR di menu bawah.'),
          line(Icons.timer_outlined,
              'Scan setelah 08:20 WIB otomatis dicatat sebagai terlambat.'),
          line(Icons.touch_app_outlined,
              'Setiap peserta hanya bisa absen satu kali per hari.'),
        ],
      ),
    );
  }
}

class _PendingTile extends StatelessWidget {
  final PengajuanModel p;
  final VoidCallback onSetuju;
  final VoidCallback onTolak;
  const _PendingTile(
      {required this.p, required this.onSetuju, required this.onTolak});

  @override
  Widget build(BuildContext context) {
    final c = jenisColor(p.jenis);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: Ui.card(context, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            InitialsAvatar(name: p.namaPkl, size: 40),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.namaPkl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Ui.text(context))),
                  Text(
                      p.jenis == PengajuanModel.telat && p.jam.isNotEmpty
                          ? '${tanggalLabel(p.tanggal)} · tiba ±${p.jam}'
                          : tanggalLabel(p.tanggal),
                      style: TextStyle(fontSize: 10.5, color: Ui.muted(context))),
                ],
              ),
            ),
            StatusPill(
                label: p.jenisLabel.toUpperCase(),
                color: c,
                icon: jenisIcon(p.jenis)),
          ]),
          const SizedBox(height: 8),
          Text(p.alasan,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12, height: 1.4, color: Ui.muted(context))),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onTolak,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.redAccent,
                  side: const BorderSide(color: AppColors.redAccent),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Tolak'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: onSetuju,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Setujui'),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _NotifTile(
      {required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Ui.tint(context, color, .10),
            borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      color: Ui.text(context),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700))),
        ]),
      );
}
