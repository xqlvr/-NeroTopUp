import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/state/providers.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});
  @override
  ConsumerState<SplashPage> createState() => _SplashState();
}

class _SplashState extends ConsumerState<SplashPage> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final session = ref.read(sessionProvider);
    final catalog = ref.read(catalogProvider);
    await Future.wait<void>([session.restore(), catalog.load(), Future<void>.delayed(const Duration(milliseconds: 1200))]);
    if (!mounted) return;
    context.go(!session.onboarded ? '/onboarding' : (!session.signedIn ? '/login' : '/home'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            builder: (c, v, ch) => Opacity(opacity: v, child: ch),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 84, height: 84, alignment: Alignment.center,
                decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(24)),
                child: const Text('N', style: TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w800)),
              ),
              gap(16),
              const Text('Nerofy', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              gap(4),
              const Text('Prototype Top Up Game (DEMO)', style: TextStyle(color: kSub)),
            ]),
          ),
        ),
      );
}
