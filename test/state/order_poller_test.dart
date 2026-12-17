import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nerofy/state/order_poller.dart';

import '../support/order_fixtures.dart';

const _fast = [Duration(milliseconds: 5)];

Future<void> _wait([int ms = 150]) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  test('memoll sampai status akhir lalu berhenti sendiri', () async {
    final seen = <String>[];
    final statuses = ['pending', 'paid', 'processing', 'success'];
    final poller = OrderPoller(
      schedule: _fast,
      fetch: () async {
        final s = statuses[seen.length];
        seen.add(s);
        return orderOf(s);
      },
    );
    poller.start();
    await _wait(300);

    expect(seen, statuses);
    expect(poller.running, false);
    poller.start(); // sudah selesai: tidak jalan lagi
    await _wait(50);
    expect(seen.length, 4);
  });

  test('galat jaringan dicatat tetapi polling berlanjut', () async {
    var calls = 0;
    final errors = <Object>[];
    final poller = OrderPoller(
      schedule: _fast,
      onError: errors.add,
      fetch: () async {
        calls++;
        if (calls < 3) throw DioException(requestOptions: RequestOptions(path: '/x'));
        return orderOf('success');
      },
    );
    poller.start();
    await _wait(300);

    expect(errors.length, 2);
    expect(calls, 3);
    expect(poller.running, false);
  });

  test('pause menghentikan polling dan resume langsung mengambil status', () async {
    var calls = 0;
    final poller = OrderPoller(schedule: const [Duration(milliseconds: 20)], fetch: () async {
      calls++;
      return orderOf('pending');
    });
    poller.start();
    await _wait(70);
    poller.pause();
    final atPause = calls;
    await _wait(80);
    expect(calls, atPause);
    expect(poller.running, false);

    poller.resume();
    await _wait(5);
    expect(calls, atPause + 1); // pengambilan langsung saat resume
    expect(poller.running, true);
    poller.stop();
  });

  test('jeda memanjang sesuai jadwal dan berhenti dengan stop()', () async {
    var calls = 0;
    final poller = OrderPoller(schedule: const [Duration(milliseconds: 10), Duration(milliseconds: 60)], fetch: () async {
      calls++;
      return orderOf('pending');
    });
    poller.start();
    await _wait(100); // 10ms lalu 60ms lalu 60ms ...: paling banyak 3 pengambilan
    expect(calls >= 2 && calls <= 3, true);
    poller.stop();
    final after = calls;
    await _wait(120);
    expect(calls, after);
  });
}
