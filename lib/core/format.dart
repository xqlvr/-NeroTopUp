String rp(int v) {
  final s = v.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return 'Rp$b';
}

String fmt(DateTime d) {
  final t = d.toUtc().add(const Duration(hours: 7));
  String z(int n) => n.toString().padLeft(2, '0');
  return '${z(t.day)}/${z(t.month)}/${t.year} ${z(t.hour)}:${z(t.minute)} WIB';
}

