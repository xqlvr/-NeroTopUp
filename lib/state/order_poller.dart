import 'dart:async';
import 'package:nerofy/domain/server_order.dart';

/// Memoll status order dengan jeda yang makin panjang (2s, 3s, 5s, 8s, lalu tetap 8s).
/// Berhenti sendiri di status akhir; [pause]/[resume] untuk app di latar belakang. Galat jaringan tidak menghentikan polling.
class OrderPoller {
  OrderPoller({
    required this.fetch,
    this.schedule = const [Duration(seconds: 2), Duration(seconds: 3), Duration(seconds: 5), Duration(seconds: 8)],
    this.onError,
  });

  final Future<ServerOrder> Function() fetch;
  final List<Duration> schedule;
  final void Function(Object error)? onError;

  Timer? _timer;
  int _step = 0;
  bool _running = false;
  bool _finished = false;
  bool _inFlight = false;

  bool get running => _running;

  void start() {
    if (_running || _finished) return;
    _running = true;
    _step = 0;
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    if (!_running) return;
    _timer = Timer(schedule[_step < schedule.length ? _step : schedule.length - 1], _tick);
  }

  Future<void> _tick() async {
    if (!_running || _inFlight) return;
    _inFlight = true;
    try {
      final o = await fetch();
      if (o.isTerminal) {
        stop();
        return;
      }
    } catch (e) {
      onError?.call(e);
    } finally {
      _inFlight = false;
    }
    _step++;
    if (_running) _arm();
  }

  /// App ke latar belakang: berhenti memoll tanpa menganggap order selesai.
  void pause() {
    _running = false;
    _timer?.cancel();
  }

  /// App kembali: ambil status sekarang juga, lalu lanjut dengan jeda dari awal.
  void resume() {
    if (_running || _finished) return;
    _running = true;
    _step = 0;
    _tick();
  }

  void stop() {
    _running = false;
    _finished = true;
    _timer?.cancel();
  }
}
