import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/demo/demo_state.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginPage> {
  final f = GlobalKey<FormState>();
  final e = TextEditingController(text: 'user@nerofy.demo');
  final p = TextEditingController(text: 'user123');
  void submit() {
    if (!f.currentState!.validate()) return;
    final err = ref.read(appProvider).login(e.text, p.text);
    if (err != null) return toast(context, err);
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            gap(40),
            const Text('Masuk', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            gap(6),
            const Text('Akun demo sudah terisi. Lihat DEMO_ACCOUNTS.md.', style: TextStyle(color: kSub)),
            gap(24),
            Form(
              key: f,
              child: Column(children: [
                Field(e, 'Email', kb: TextInputType.emailAddress, v: (s) => (s == null || !s.contains('@')) ? 'Email tidak valid' : null),
                Field(p, 'Kata sandi', obscure: true, v: (s) => (s == null || s.length < 6) ? 'Minimal 6 karakter' : null),
              ]),
            ),
            gap(8),
            Btn('Masuk', submit),
            gap(12),
            Btn('Buat akun baru', () => context.push('/register'), secondary: true),
          ]),
        ),
      );
}

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});
  @override
  ConsumerState<RegisterPage> createState() => _RegState();
}

class _RegState extends ConsumerState<RegisterPage> {
  final f = GlobalKey<FormState>();
  final n = TextEditingController(), e = TextEditingController(), p = TextEditingController();
  @override
  Widget build(BuildContext context) => Pg(
        'Daftar',
        ListView(padding: const EdgeInsets.all(24), children: [
          Form(
            key: f,
            child: Column(children: [
              Field(n, 'Nama', v: (s) => (s == null || s.trim().length < 2) ? 'Isi nama' : null),
              Field(e, 'Email', kb: TextInputType.emailAddress, v: (s) => (s == null || !s.contains('@')) ? 'Email tidak valid' : null),
              Field(p, 'Kata sandi', obscure: true, v: (s) => (s == null || s.length < 6) ? 'Minimal 6 karakter' : null),
            ]),
          ),
          gap(8),
          Btn('Daftar', () {
            if (!f.currentState!.validate()) return;
            final err = ref.read(appProvider).register(n.text, e.text, p.text);
            if (err != null) return toast(context, err);
            context.go('/home');
          }),
        ]),
      );
}
