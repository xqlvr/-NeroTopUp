import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nerofy/core/config.dart';
import 'package:nerofy/demo/demo_state.dart';
import 'package:nerofy/state/catalog.dart';
import 'package:nerofy/state/deps.dart';
import 'package:nerofy/state/orders.dart';
import 'package:nerofy/state/session.dart';

/// Di-override di main() (dan di tes) dengan Deps yang sudah dirakit.
final depsProvider = Provider<Deps>((ref) => throw UnimplementedError('depsProvider belum di-override'));

final configProvider = Provider<AppConfig>((ref) => ref.watch(depsProvider).config);
final sessionProvider = ChangeNotifierProvider<SessionController>((ref) => ref.watch(depsProvider).session);
final catalogProvider = ChangeNotifierProvider<CatalogController>((ref) => ref.watch(depsProvider).catalog);

final ordersProvider = ChangeNotifierProvider<OrderController>((ref) => ref.watch(depsProvider).orders);

/// Status DEMO (order, notifikasi, admin lokal) + fasad ke sesi dan katalog.
final appProvider = ChangeNotifierProvider<AppCtl>((ref) => ref.watch(depsProvider).app);
