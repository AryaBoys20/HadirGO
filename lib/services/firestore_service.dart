import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/absensi_config.dart';
import '../models/attendance_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<String> streamNamaSekolah() {
    return _db.collection('settings').doc('sekolah').snapshots().map(
          (doc) => doc.data()?['namaSekolah'] ?? 'HadirGo',
        );
  }

  // Catatan: query hanya memakai satu filter (uidPkl) lalu disaring/diurutkan
  // di aplikasi, supaya TIDAK butuh composite index Firestore.
  Stream<List<AttendanceModel>> streamAbsensiHariIni() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);
    return streamRiwayat().map((list) {
      final today = Wib.dateOnly(Wib.now());
      return list.where((a) => Wib.dateOnly(Wib.from(a.timestamp)) == today).toList();
    });
  }

  Stream<List<AttendanceModel>> streamRiwayat() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);
    return _db
        .collection('attendance')
        .where('uidPkl', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list =
          snap.docs.map((d) => AttendanceModel.fromFirestore(d)).toList();
      list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return list;
    });
  }

  Future<String> buatSesiQR() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw Exception('Sesi login tidak ditemukan. Silakan masuk kembali.');
    }
    final sessionRef = _db.collection('sessions').doc();
    await sessionRef.set({
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return sessionRef.id;
  }

  Future<void> simpanAbsensi(String sessionId, String namaPkl) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw Exception('Sesi login tidak ditemukan. Silakan masuk kembali.');
    }

    final today = Wib.dateOnly(Wib.now());
    final cek = await _db
        .collection('attendance')
        .where('uidPkl', isEqualTo: uid)
        .get();
    final sudah = cek.docs.any((d) =>
        Wib.dateOnly(Wib.from(AttendanceModel.fromFirestore(d).timestamp)) ==
        today);
    if (sudah) {
      throw Exception('Kamu sudah absen hari ini!');
    }

    await _db.collection('attendance').add({
      'uidPkl': uid,
      'namaPkl': namaPkl,
      'sessionId': sessionId,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }
}
