import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/errors.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginState();
}

enum _Step { email, code, name }

class _LoginState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _code = TextEditingController();
  final _name = TextEditingController();
  _Step _step = _Step.email;
  bool _busy = false;
  String? _error;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: ref.read(configProvider).demo ? 'user@nerofy.demo' : '');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _cooldown = _cooldown - 1);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await job();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'name_required') {
        setState(() => _step = _Step.name);
      } else {
        setState(() => _error = friendlyError(e));
        if (e.code == 'rate_limited' && e.retryAfter != null) _startCooldown(e.retryAfter!);
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _sendCode() async {
    if (_step == _Step.email && !_form.currentState!.validate()) return;
    await _run(() async {
      await ref.read(sessionProvider).requestOtp(_email.text);
      if (!mounted) return;
      setState(() => _step = _Step.code);
      _startCooldown(60);
    });
  }

  Future<void> _verify() async {
    if (!_form.currentState!.validate()) return;
    await _run(() async {
      await ref.read(sessionProvider).verifyOtp(_email.text, _code.text, name: _step == _Step.name ? _name.text : null);
      if (!mounted) return;
      context.go('/home');
    });
  }

  void _backToEmail() => setState(() {
        _step = _Step.email;
        _code.clear();
        _error = null;
        _timer?.cancel();
        _cooldown = 0;
      });

  String get _title => switch (_step) {
        _Step.email => 'Masuk atau Daftar',
        _Step.code => 'Masukkan kode',
        _Step.name => 'Siapa nama Anda?',
      };

  String get _subtitle => switch (_step) {
        _Step.email => 'Kami kirim kode 6 digit ke email Anda. Tanpa kata sandi.',
        _Step.code => 'Kode dikirim ke ${_email.text.trim()}',
        _Step.name => 'Ini login pertama Anda. Nama dipakai di profil dan invoice.',
      };

  List<Widget> _fields() => switch (_step) {
        _Step.email => [
            Field(_email, 'Email', kb: TextInputType.emailAddress, v: (s) => (s == null || !s.contains('@')) ? 'Email tidak valid' : null),
          ],
        _Step.code => [
            Field(_code, 'Kode 6 digit', kb: TextInputType.number, v: (s) => RegExp(r'^\d{6}$').hasMatch((s ?? '').trim()) ? null : 'Kode terdiri dari 6 digit'),
          ],
        _Step.name => [
            Field(_name, 'Nama lengkap', v: (s) => (s ?? '').trim().length < 2 ? 'Isi nama (minimal 2 huruf)' : null),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(configProvider).demo;
    final primary = switch (_step) { _Step.email => 'Kirim Kode', _Step.code => 'Verifikasi', _Step.name => 'Lanjut' };
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          gap(40),
          Text(_title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
          gap(6),
          Text(_subtitle, style: const TextStyle(color: kSub)),
          gap(24),
          if (demo) ...[
            const DemoBanner(text: 'DEMO: kode verifikasi selalu 123456. Akun: user@nerofy.demo atau admin@nerofy.demo.'),
            gap(16),
          ],
          Form(key: _form, child: Column(children: _fields())),
          if (_error != null)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: kErr))),
          Btn(_busy ? 'Memproses...' : primary, _busy ? null : () => _step == _Step.email ? _sendCode() : _verify()),
          gap(12),
          if (_step == _Step.code) ...[
            Btn(_cooldown > 0 ? 'Kirim ulang kode ($_cooldown dtk)' : 'Kirim ulang kode', (_cooldown > 0 || _busy) ? null : _sendCode, secondary: true),
            gap(8),
          ],
          if (_step != _Step.email) Btn('Ganti email', _busy ? null : _backToEmail, secondary: true),
        ]),
      ),
    );
  }
}
