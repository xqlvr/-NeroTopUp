import 'dart:async';
import 'package:flutter/material.dart';

class CountdownText extends StatefulWidget {
  const CountdownText(this.expiresAt, {super.key, this.style, this.onExpired});

  final DateTime expiresAt;
  final TextStyle? style;
  final VoidCallback? onExpired;

  @override
  State<CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<CountdownText> {
  Timer? _timer;
  late Duration _left;

  Duration _remaining() {
    final d = widget.expiresAt.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  @override
  void initState() {
    super.initState();
    _left = _remaining();
    if (_left == Duration.zero) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final r = _remaining();
      setState(() => _left = r);
      if (r == Duration.zero) {
        t.cancel();
        widget.onExpired?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final h = _left.inHours;
    final text = h > 0 ? '$h:${_two(_left.inMinutes % 60)}:${_two(_left.inSeconds % 60)}' : '${_two(_left.inMinutes)}:${_two(_left.inSeconds % 60)}';
    return Text(text, style: widget.style);
  }
}
