import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/app.dart';
import 'package:nerofy/core/config.dart';
import 'package:nerofy/state/deps.dart';
import 'package:nerofy/state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final deps = await Deps.create(AppConfig.fromEnvironment());
  runApp(ProviderScope(overrides: [depsProvider.overrideWithValue(deps)], child: const NerofyApp()));
}
