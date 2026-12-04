import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class TambahPklScreen extends StatefulWidget {
  const TambahPklScreen({super.key});

  @override
  State<TambahPklScreen> createState() => _TambahPklScreenState();
}

class _TambahPklScreenState extends State<TambahPklScreen> {
  final _nama = TextEditingController();
  final _asalSekolah = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _auth = AuthService();
  bool _loading = false;

  @override
  void dispose() {
    _nama.dispose();
    _asalSekolah.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final nama = _nama.text.trim();
    final asalSekolah = _asalSekolah.text.trim();
    final email = _email.text.trim();
    final pass = _pass.text;

    if (nama.isEmpty || asalSekolah.isEmpty || email.isEmpty || pass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua kolom wajib diisi!')),
      );
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Format email tidak valid!')),
      );
      return;
    }
    if (pass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password minimal 6 karakter!')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      await _auth.daftarkanPklBaru(nama, asalSekolah, email, pass);

      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Akun berhasil dibuat!')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final raw = e.toString().toLowerCase();
      String message;
      if (raw.contains('weak-password') ||
          raw.contains('at least 6 characters')) {
        message = 'Password harus terdiri dari minimal 6 karakter.';
      } else if (raw.contains('email-already-in-use')) {
        message = 'Email sudah digunakan oleh akun lain.';
      } else if (raw.contains('invalid-email')) {
        message = 'Format email tidak valid.';
      } else if (raw.contains('network-request-failed')) {
        message = 'Koneksi internet bermasalah. Silakan coba lagi.';
      } else {
        message = e.toString().replaceFirst('Exception: ', '');
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Tambah Anak PKL'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.darkText,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            TextField(
              controller: _nama,
              decoration: const InputDecoration(
                labelText: 'Nama Lengkap',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _asalSekolah,
              decoration: const InputDecoration(
                labelText: 'Asal Sekolah',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.school),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _pass,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _loading ? null : _simpan,
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Daftarkan Akun',
                        style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
