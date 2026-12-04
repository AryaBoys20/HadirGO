import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<UserModel?> login(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final doc =
          await _firestore.collection('users').doc(cred.user!.uid).get();
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc.data()!, cred.user!.uid);
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? 'Login gagal');
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
  }

  Future<void> daftarkanPklBaru(
      String nama, String asalSekolah, String email, String password,
      {String jurusan = ''}) async {
    // Auth sekunder mencegah sesi admin/pembimbing yang sedang aktif tertimpa.
    final primaryApp = Firebase.app();
    final secondaryApp = await Firebase.initializeApp(
      name: 'secondary',
      options: primaryApp.options,
    );
    final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
    final secondaryDb = FirebaseFirestore.instanceFor(app: secondaryApp);
    var accountCreated = false;

    try {
      final credential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      accountCreated = true;

      await secondaryDb.collection('users').doc(credential.user!.uid).set({
        'nama': nama.trim(),
        'asalSekolah': asalSekolah.trim(),
        'jurusan': jurusan.trim(),
        'email': email.trim(),
        'role': 'pkl',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseAuthException catch (e) {
      throw Exception('Gagal mendaftar: ${e.message ?? e.code}');
    } catch (e) {
      // Jika profil Firestore gagal dibuat, hapus akun Auth sekunder agar
      // email tidak tertinggal sebagai akun tanpa profil.
      if (accountCreated) {
        try {
          await secondaryAuth.currentUser?.delete();
        } catch (_) {}
      }
      throw Exception('Gagal mendaftar: ${e.toString()}');
    } finally {
      try {
        await secondaryAuth.signOut();
      } catch (_) {}
      try {
        await secondaryApp.delete();
      } catch (_) {}
    }
  }
}
