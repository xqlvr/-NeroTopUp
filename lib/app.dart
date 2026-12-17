import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nerofy/core/ui.dart';
import 'package:nerofy/features/admin/admin_page.dart';
import 'package:nerofy/features/auth/login_page.dart';
import 'package:nerofy/features/checkout/checkout_page.dart';
import 'package:nerofy/features/checkout/method_page.dart';
import 'package:nerofy/features/checkout/pay_page.dart';
import 'package:nerofy/features/checkout/processing_page.dart';
import 'package:nerofy/features/checkout/success_page.dart';
import 'package:nerofy/features/game/account_page.dart';
import 'package:nerofy/features/game/game_detail_page.dart';
import 'package:nerofy/features/game/products_page.dart';
import 'package:nerofy/features/home/home_shell.dart';
import 'package:nerofy/features/home/search_page.dart';
import 'package:nerofy/features/onboarding/onboarding_page.dart';
import 'package:nerofy/features/onboarding/splash_page.dart';
import 'package:nerofy/features/orders/order_detail_page.dart';
import 'package:nerofy/features/profile/about_page.dart';
import 'package:nerofy/features/profile/help_page.dart';
import 'package:nerofy/features/profile/notifications_page.dart';
import 'package:nerofy/features/profile/settings_page.dart';
import 'package:nerofy/state/providers.dart';
import 'package:nerofy/state/session.dart';

String _id(GoRouterState s) => s.pathParameters['id']!;

/// Router mendengarkan [session]: bila sesi berakhir (mis. refresh token dicabut), pengguna dialihkan ke /login.
GoRouter buildRouter(SessionController session) => GoRouter(
      refreshListenable: session,
      redirect: (context, state) {
        const open = {'/', '/onboarding', '/login'};
        if (open.contains(state.matchedLocation)) return null;
        if (!session.restored) return '/';
        if (!session.signedIn) return '/login';
        return null;
      },
      routes: [
        GoRoute(path: '/', builder: (c, s) => const SplashPage()),
        GoRoute(path: '/onboarding', builder: (c, s) => const OnboardingPage()),
        GoRoute(path: '/login', builder: (c, s) => const LoginPage()),
        GoRoute(path: '/home', builder: (c, s) => const HomeShell()),
        GoRoute(path: '/search', builder: (c, s) => const SearchPage()),
        GoRoute(path: '/game/:id', builder: (c, s) => GameDetailPage(_id(s))),
        GoRoute(path: '/game/:id/products', builder: (c, s) => ProductsPage(_id(s))),
        GoRoute(path: '/game/:id/account', builder: (c, s) => AccountPage(_id(s), s.uri.queryParameters['p'] ?? '')),
        GoRoute(path: '/checkout/:id', builder: (c, s) => CheckoutPage(_id(s))),
        GoRoute(path: '/method/:id', builder: (c, s) => MethodPage(_id(s))),
        GoRoute(path: '/pay/:id/:m', builder: (c, s) => PayPage(_id(s), s.pathParameters['m']!)),
        GoRoute(path: '/success/:id', builder: (c, s) => SuccessPage(_id(s))),
        GoRoute(path: '/processing/:id', builder: (c, s) => ProcessingPage(_id(s))),
        GoRoute(path: '/order/:id', builder: (c, s) => OrderDetailPage(_id(s))),
        GoRoute(path: '/notifications', builder: (c, s) => const NotificationsPage()),
        GoRoute(path: '/settings', builder: (c, s) => const SettingsPage()),
        GoRoute(path: '/help', builder: (c, s) => const HelpPage()),
        GoRoute(path: '/about', builder: (c, s) => const AboutPage()),
        GoRoute(path: '/admin', builder: (c, s) => const AdminPage()),
      ],
    );

class NerofyApp extends ConsumerStatefulWidget {
  const NerofyApp({super.key});

  @override
  ConsumerState<NerofyApp> createState() => _NerofyAppState();
}

class _NerofyAppState extends ConsumerState<NerofyApp> {
  late final GoRouter _router = buildRouter(ref.read(sessionProvider));

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: 'Nerofy',
        debugShowCheckedModeBanner: false,
        routerConfig: _router,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: kAccent).copyWith(primary: kAccent, surface: kBg),
          scaffoldBackgroundColor: kBg,
          textTheme: Typography.blackMountainView.apply(bodyColor: kText, displayColor: kText),
          pageTransitionsTheme: const PageTransitionsTheme(builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          }),
        ),
      );
}
