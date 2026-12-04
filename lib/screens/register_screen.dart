import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _sekolah = TextEditingController();
  final _jurusan = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _hidePassword = true;
  bool _hideConfirmation = true;
  bool _agree = false;
  bool _loading = false;

  @override
  void dispose() {
    _nama.dispose();
    _sekolah.dispose();
    _jurusan.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (!_agree) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Setujui ketentuan pendaftaran terlebih dahulu.')));
      return;
    }
    setState(() => _loading = true);
    try {
      await AuthService().daftarkanPklBaru(
        _nama.text.trim(),
        _sekolah.text.trim(),
        _email.text.trim(),
        _password.text,
        jurusan: _jurusan.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pendaftaran berhasil. Silakan masuk menggunakan akun Anda.'), backgroundColor: AppColors.primaryGreen));
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      final message = switch (e.code) {
        'email-already-in-use' => 'Email sudah digunakan oleh akun lain.',
        'invalid-email' => 'Format email tidak valid.',
        'weak-password' => 'Kata sandi terlalu lemah. Gunakan minimal 8 karakter.',
        'network-request-failed' => 'Koneksi internet bermasalah. Coba lagi.',
        _ => 'Pendaftaran gagal. Periksa data dan coba kembali.',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: AppColors.redAccent));
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message.isEmpty ? 'Pendaftaran gagal. Coba lagi.' : message), backgroundColor: AppColors.redAccent));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _required(String? value, String label) => value == null || value.trim().isEmpty ? '$label wajib diisi.' : null;

  InputDecoration _decoration(String hint, IconData icon, {Widget? suffix}) => InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.secondaryText),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF0F4FF),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5)),
      );

  Widget _field(String label, TextEditingController controller, String hint, IconData icon, {String? Function(String?)? validator, TextInputType? keyboardType, bool obscure = false, Widget? suffix}) => Padding(
        padding: const EdgeInsets.only(bottom: 17),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF354239), fontSize: 13)),
          const SizedBox(height: 8),
          TextFormField(controller: controller, keyboardType: keyboardType, obscureText: obscure, textInputAction: TextInputAction.next, autocorrect: false, decoration: _decoration(hint, icon, suffix: suffix), validator: validator),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(backgroundColor: AppColors.background, elevation: 0, leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.pop(context)), title: const Text('Register Screen', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.forestGreen)), centerTitle: true),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 25, 24, 58),
              decoration: const BoxDecoration(gradient: AppColors.gradientPrimary, borderRadius: BorderRadius.vertical(bottom: Radius.circular(38))),
              child: Column(children: [
                Container(width: 76, height: 76, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(23)), child: const Icon(Icons.school_rounded, color: AppColors.forestGreen, size: 43)),
                const SizedBox(height: 13),
                const Text('HadirGo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 29)),
                const SizedBox(height: 4),
                Text('Daftar & Mulai Aktivitas PKL UNJANI', style: TextStyle(color: Colors.white.withValues(alpha: .82), fontWeight: FontWeight.w600, fontSize: 13)),
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -30),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 540),
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: AppShadow.cardLifted),
                  child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _field('Nama Lengkap *', _nama, 'Contoh: Muhammad Arya Pratama', Icons.person_outline_rounded, validator: (v) => _required(v, 'Nama lengkap')),
                    _field('Asal Sekolah / Kampus *', _sekolah, 'Nama sekolah atau universitas', Icons.account_balance_outlined, validator: (v) => _required(v, 'Asal sekolah')),
                    _field('Jurusan / Divisi PKL *', _jurusan, 'Contoh: Rekayasa Perangkat Lunak / IT Support', Icons.work_outline_rounded, validator: (v) => _required(v, 'Jurusan / divisi')),
                    _field('Alamat Email *', _email, 'nama@email.com', Icons.mail_outline_rounded, keyboardType: TextInputType.emailAddress, validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) return 'Email wajib diisi.';
                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) return 'Masukkan email yang valid.';
                      return null;
                    }),
                    _field('Kata Sandi *', _password, 'Buat kata sandi aman (min. 8 karakter)', Icons.lock_outline_rounded, obscure: _hidePassword, suffix: IconButton(onPressed: () => setState(() => _hidePassword = !_hidePassword), icon: Icon(_hidePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined)), validator: (v) {
                      if (v == null || v.isEmpty) return 'Kata sandi wajib diisi.';
                      if (v.length < 8) return 'Kata sandi minimal 8 karakter.';
                      return null;
                    }),
                    _field('Konfirmasi Kata Sandi *', _confirmation, 'Ulangi kata sandi', Icons.lock_reset_rounded, obscure: _hideConfirmation, suffix: IconButton(onPressed: () => setState(() => _hideConfirmation = !_hideConfirmation), icon: Icon(_hideConfirmation ? Icons.visibility_off_outlined : Icons.visibility_outlined)), validator: (v) {
                      if (v == null || v.isEmpty) return 'Konfirmasi kata sandi wajib diisi.';
                      if (v != _password.text) return 'Kata sandi tidak sama.';
                      return null;
                    }),
                    const SizedBox(height: 2),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Checkbox(value: _agree, activeColor: AppColors.primaryGreen, onChanged: _loading ? null : (v) => setState(() => _agree = v ?? false)),
                      const Expanded(child: Padding(padding: EdgeInsets.only(top: 11), child: Text('Saya menyetujui ketentuan dan tata tertib PKL serta verifikasi kehadiran berbasis geolokasi.', style: TextStyle(color: Color(0xFF58645C), fontSize: 12, height: 1.45)))),
                    ]),
                    const SizedBox(height: 18),
                    SizedBox(height: 54, child: DecoratedBox(
                      decoration: BoxDecoration(gradient: AppColors.gradientPrimary, borderRadius: BorderRadius.circular(30), boxShadow: AppShadow.lifted),
                      child: ElevatedButton.icon(onPressed: _loading ? null : _register, icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.arrow_forward_rounded), label: Text(_loading ? 'Mendaftarkan...' : 'Daftar Sekarang', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)), style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, disabledBackgroundColor: Colors.transparent, shadowColor: Colors.transparent, foregroundColor: Colors.white, shape: const StadiumBorder())),
                    )),
                    const SizedBox(height: 18),
                    Center(child: Wrap(alignment: WrapAlignment.center, children: [
                      const Text('Sudah punya akun? ', style: TextStyle(color: Color(0xFF58645C), fontSize: 13)),
                      GestureDetector(onTap: _loading ? null : () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen())), child: const Text('Masuk di sini', style: TextStyle(color: AppColors.forestGreen, fontWeight: FontWeight.w800, fontSize: 13))),
                    ])),
                  ])),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
