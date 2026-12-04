import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../widgets/splash_view.dart';
import 'login_screen.dart';
import 'main_shell.dart';
import 'pkl_home_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});
  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    await Future.delayed(const Duration(milliseconds: 300));
    Widget target;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        target = const LoginScreen();
      } else {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (!doc.exists) {
          await FirebaseAuth.instance.signOut();
          target = const LoginScreen();
        } else {
          final data = doc.data() ?? {};
          final role = (data['role'] ?? '').toString().toLowerCase().trim();
          if (role == 'admin' || role == 'pembimbing') {
            target = const MainShell();
          } else if ((role == 'pkl' || role == 'user')) {
            target = const PklHomeScreen();
          } else {
            await FirebaseAuth.instance.signOut();
            target = const LoginScreen();
          }
        }
      }
    } catch (_) {
      target = const LoginScreen();
    }

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => target,
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Tampilan identik dengan splash (100%) agar transisi tidak berkedip.
    return const SplashView(progress: 1, statusText: 'Siap Masuk!');
  }
}
