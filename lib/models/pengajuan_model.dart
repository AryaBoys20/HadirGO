import 'package:cloud_firestore/cloud_firestore.dart';

/// Pengajuan peserta PKL: izin, sakit, atau pemberitahuan akan terlambat.
class PengajuanModel {
  static const izin = 'izin';
  static const sakit = 'sakit';
  static const telat = 'telat';

  static const menungguStatus = 'menunggu';
  static const disetujuiStatus = 'disetujui';
  static const ditolakStatus = 'ditolak';

  final String id;
  final String uidPkl;
  final String namaPkl;
  final String jenis; // izin | sakit | telat
  final String tanggal; // yyyy-MM-dd (tanggal WIB yang dituju)
  final String jam; // HH:mm, hanya untuk jenis telat
  final String alasan;
  final String status; // menunggu | disetujui | ditolak
  final String catatan; // catatan pembimbing
  final DateTime createdAt;

  PengajuanModel({
    required this.id,
    required this.uidPkl,
    required this.namaPkl,
    required this.jenis,
    required this.tanggal,
    required this.jam,
    required this.alasan,
    required this.status,
    required this.catatan,
    required this.createdAt,
  });

  bool get menunggu => status == menungguStatus;
  bool get disetujui => status == disetujuiStatus;
  bool get ditolak => status == ditolakStatus;
  bool get isIzinAtauSakit => jenis == izin || jenis == sakit;

  String get jenisLabel =>
      jenis == izin ? 'Izin' : (jenis == sakit ? 'Sakit' : 'Telat');

  String get statusLabel =>
      menunggu ? 'MENUNGGU' : (disetujui ? 'DISETUJUI' : 'DITOLAK');

  /// Tanggal sebagai DateTime UTC 00:00 (sama dengan Wib.dateOnly).
  DateTime get tanggalDate {
    final p = tanggal.split('-');
    if (p.length != 3) return DateTime.utc(1970);
    return DateTime.utc(
        int.tryParse(p[0]) ?? 1970, int.tryParse(p[1]) ?? 1, int.tryParse(p[2]) ?? 1);
  }

  /// Kunci tanggal yyyy-MM-dd dari komponen tahun/bulan/hari.
  static String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  factory PengajuanModel.fromFirestore(DocumentSnapshot doc) {
    final m = (doc.data() as Map<String, dynamic>?) ?? {};
    final raw = m['createdAt'];
    return PengajuanModel(
      id: doc.id,
      uidPkl: (m['uidPkl'] ?? '').toString(),
      namaPkl: (m['namaPkl'] ?? '').toString(),
      jenis: (m['jenis'] ?? izin).toString(),
      tanggal: (m['tanggal'] ?? '').toString(),
      jam: (m['jam'] ?? '').toString(),
      alasan: (m['alasan'] ?? '').toString(),
      status: (m['status'] ?? menungguStatus).toString(),
      catatan: (m['catatanPembimbing'] ?? '').toString(),
      createdAt: raw is Timestamp ? raw.toDate() : DateTime.now(),
    );
  }
}
