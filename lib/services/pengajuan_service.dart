import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/pengajuan_model.dart';

/// Koleksi Firestore: `pengajuan`.
/// Semua query hanya memakai satu filter (atau tanpa filter) dan diurutkan di
/// aplikasi, jadi TIDAK membutuhkan composite index.
class PengajuanService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('pengajuan');

  List<PengajuanModel> _sorted(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs.map((d) => PengajuanModel.fromFirestore(d)).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Pengajuan milik user yang sedang login.
  Stream<List<PengajuanModel>> streamSaya() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);
    return _col.where('uidPkl', isEqualTo: uid).snapshots().map(_sorted);
  }

  /// Seluruh pengajuan (untuk pembimbing).
  Stream<List<PengajuanModel>> streamSemua() =>
      _col.snapshots().map(_sorted);

  Future<void> ajukan({
    required String jenis,
    required DateTime tanggal,
    required String alasan,
    String jam = '',
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw Exception('Sesi login tidak ditemukan. Silakan masuk kembali.');
    }
    final teks = alasan.trim();
    if (teks.length < 5) {
      throw Exception('Alasan minimal 5 karakter.');
    }
    if (jenis == PengajuanModel.telat && jam.isEmpty) {
      throw Exception('Isi perkiraan jam kedatangan.');
    }
    final key = PengajuanModel.key(tanggal);

    final sudah = await _col.where('uidPkl', isEqualTo: uid).get();
    final dobel = sudah.docs.map((d) => PengajuanModel.fromFirestore(d)).any(
        (p) => p.tanggal == key && p.jenis == jenis && !p.ditolak);
    if (dobel) {
      throw Exception(
          'Pengajuan ${jenis == PengajuanModel.telat ? 'telat' : jenis} untuk tanggal ini sudah ada.');
    }

    final userDoc = await _db.collection('users').doc(uid).get();
    final nama =
        (userDoc.data()?['nama'] ?? userDoc.data()?['name'] ?? 'Peserta PKL')
            .toString();

    await _col.add({
      'uidPkl': uid,
      'namaPkl': nama,
      'jenis': jenis,
      'tanggal': key,
      'jam': jam,
      'alasan': teks,
      'status': PengajuanModel.menungguStatus,
      'catatanPembimbing': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Peserta membatalkan pengajuannya yang masih menunggu.
  Future<void> batalkan(String id) => _col.doc(id).delete();

  /// Pembimbing menyetujui / menolak.
  Future<void> putuskan(String id,
      {required bool setuju, String catatan = ''}) {
    return _col.doc(id).update({
      'status': setuju
          ? PengajuanModel.disetujuiStatus
          : PengajuanModel.ditolakStatus,
      'catatanPembimbing': catatan.trim(),
      'diputuskanOleh': _auth.currentUser?.uid ?? '',
      'diputuskanAt': FieldValue.serverTimestamp(),
    });
  }
}
