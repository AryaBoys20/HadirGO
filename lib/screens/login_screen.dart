import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import '../widgets/app_snackbar.dart';
import 'main_shell.dart';
import 'pkl_home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  bool _remember = true;
  static const _kRememberEmail = 'hadirgo_remember_email';

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  Future<void> _loadRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kRememberEmail);
      if (saved != null && saved.isNotEmpty && mounted) {
        setState(() => _email.text = saved);
      }
    } catch (_) {}
  }

  Future<void> _saveRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_remember) {
        await prefs.setString(_kRememberEmail, _email.text.trim());
      } else {
        await prefs.remove(_kRememberEmail);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _translateError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'invalid-credential':
      case 'wrong-password':
        return 'Email atau kata sandi tidak sesuai.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-disabled':
        return 'Akun ini sedang dinonaktifkan.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa jaringan Anda.';
      default:
        return 'Login gagal. Periksa kembali data Anda.';
    }
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(credential.user!.uid)
          .get();
      if (!doc.exists) {
        await FirebaseAuth.instance.signOut();
        throw Exception('Profil akun belum terdaftar. Hubungi administrator.');
      }
      final data = doc.data() ?? {};
      final role = (data['role'] ?? '').toString().toLowerCase().trim();
      final Widget destination;
      if (role == 'admin' || role == 'pembimbing') {
        destination = const MainShell();
      } else if (role == 'pkl' || role == 'user') {
        destination = const PklHomeScreen();
      } else {
        await FirebaseAuth.instance.signOut();
        throw Exception('Role akun tidak dikenali. Hubungi administrator.');
      }
      await _saveRemembered();
      if (!mounted) return;
      AppSnackbar.success(
        context,
        'Selamat datang, ${data['nama'] ?? data['name'] ?? 'Peserta'}.',
        title: 'Berhasil Login',
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => destination),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, _translateError(e), title: 'Login Gagal');
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '').trim();
      AppSnackbar.error(
        context,
        message.isEmpty ? 'Terjadi kesalahan. Silakan coba lagi.' : message,
        title: 'Login Gagal',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      AppSnackbar.info(context, 'Masukkan email terlebih dahulu.', title: 'Reset Kata Sandi');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      AppSnackbar.success(context, 'Tautan reset telah dikirim ke $email.', title: 'Email Terkirim');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, _translateError(e), title: 'Gagal Mengirim');
    }
  }

  InputDecoration _fieldDecoration(String hint, IconData icon,
          {Widget? suffix}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF7B8680), fontSize: 15),
        prefixIcon: Icon(icon, color: AppColors.ink, size: 24),
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.fieldBlue,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide:
                const BorderSide(color: AppColors.primaryGreen, width: 1.5)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: AppColors.redAccent, width: 1.2)),
        focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: AppColors.redAccent, width: 1.5)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            // ===== HEADER HIJAU =====
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                  24, MediaQuery.of(context).padding.top + 44, 24, 92),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF003D1D), Color(0xFF006B35)],
                ),
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(48)),
              ),
              child: Column(children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    gradient: AppColors.gradientPrimary,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 18,
                          offset: const Offset(0, 8)),
                    ],
                  ),
                  child: const Icon(Icons.school_rounded,
                      size: 44, color: Colors.white),
                ),
                const SizedBox(height: 16),
                const Text('HadirGo',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1)),
                const SizedBox(height: 4),
                const Text('Smart Attendance Management',
                    style: TextStyle(
                        color: AppColors.mintGreen,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
            // ===== KARTU FORM =====
            Transform.translate(
              offset: const Offset(0, -56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 520),
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 26),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: AppShadow.cardLifted,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Selamat Datang Kembali 👋',
                            style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                                letterSpacing: -0.7)),
                        const SizedBox(height: 6),
                        const Text(
                            'Masuk untuk melanjutkan aktivitas absensi PKL Anda.',
                            style: TextStyle(
                                color: Color(0xFF3F4A44),
                                fontSize: 15,
                                height: 1.4)),
                        const SizedBox(height: 22),
                        const _FieldLabel('Email atau Nomor Induk',
                            trailing: 'Aktif', trailingGreen: true),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          decoration: _fieldDecoration(
                              'nama@siswa.sch.id / NIS',
                              Icons.alternate_email_rounded),
                          validator: (value) {
                            final v = value?.trim() ?? '';
                            if (v.isEmpty) return 'Email wajib diisi.';
                            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(v)) {
                              return 'Masukkan email yang valid.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 18),
                        const _FieldLabel('Kata Sandi',
                            trailing: 'Min. 8 karakter'),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _password,
                          obscureText: _obscure,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _login(),
                          autofillHints: const [AutofillHints.password],
                          decoration: _fieldDecoration(
                            'Masukkan kata sandi akun',
                            Icons.lock_clock_outlined,
                            suffix: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                  _obscure
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: AppColors.ink),
                            ),
                          ),
                          validator: (value) =>
                              (value == null || value.isEmpty)
                                  ? 'Kata sandi wajib diisi.'
                                  : null,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () =>
                                  setState(() => _remember = !_remember),
                              child: Row(children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: _remember
                                        ? AppColors.primaryGreen
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: AppColors.primaryGreen,
                                        width: 1.6),
                                  ),
                                  child: _remember
                                      ? const Icon(Icons.check_rounded,
                                          size: 18, color: Colors.white)
                                      : null,
                                ),
                                const SizedBox(width: 10),
                                const Text('Ingat Saya',
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF26332B))),
                              ]),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: _loading ? null : _forgotPassword,
                              child: const Text('Lupa Password?',
                                  style: TextStyle(
                                      color: AppColors.primaryGreen,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [
                                Color(0xFF1B5E37),
                                Color(0xFF006B35)
                              ]),
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: AppShadow.lifted,
                            ),
                            child: ElevatedButton.icon(
                              onPressed: _loading ? null : _login,
                              icon: _loading
                                  ? const SizedBox(
                                      width: 19,
                                      height: 19,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.arrow_forward_rounded),
                              iconAlignment: IconAlignment.end,
                              label: Text(
                                  _loading ? 'Memproses...' : 'Masuk Sekarang',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 17)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                disabledBackgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                disabledForegroundColor: Colors.white70,
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Center(
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Belum punya akun? ',
                                  style: TextStyle(
                                      color: Color(0xFF3F4A44), fontSize: 17)),
                              GestureDetector(
                                onTap: _loading
                                    ? null
                                    : () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) =>
                                                const RegisterScreen())),
                                child: const Text('Daftar',
                                    style: TextStyle(
                                        color: AppColors.primaryGreen,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -34),
              child: const Padding(
                padding: EdgeInsets.only(bottom: 24),
                child: Text('HadirGo © 2025 - All Rights Reserved',
                    style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 13,
                        letterSpacing: 0.3)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  final String? trailing;
  final bool trailingGreen;
  const _FieldLabel(this.text, {this.trailing, this.trailingGreen = false});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(text,
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: AppColors.ink)),
          if (trailing != null)
            Text(trailing!,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight:
                        trailingGreen ? FontWeight.w600 : FontWeight.w400,
                    color: trailingGreen
                        ? AppColors.primaryGreen
                        : AppColors.secondaryText)),
        ],
      );
}
