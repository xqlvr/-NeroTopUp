#!/usr/bin/env python3
"""Gerbang impor Dart (tanpa Flutter SDK). Memeriksa lib/ dan test/:

  1. NAMA proyek yang dipakai harus punya impor ke file yang mendefinisikannya (menghormati show/hide).
  2. NAMA SDK/paket yang dikenali (WidgetsFlutterBinding, runApp, Cupertino*, rootBundle, Clipboard,
     Timer, jsonDecode, testWidgets, ...) harus punya impor yang menyediakannya.
  3. Impor proyek / dart:* / paket non-Flutter / services / cupertino yang tidak dipakai (warning analyzer).
  4. Simbol publik ganda, impor ke file yang tidak ada.
Keluar kode 1 bila ada galat. Nama yang tidak dikenal hanya dicetak untuk ditinjau (tidak menggagalkan).
"""
import glob, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = lambda t: set(t.split())

FOUNDATION = S("ChangeNotifier ValueNotifier Listenable VoidCallback ValueChanged kDebugMode kReleaseMode debugPrint "
               "TargetPlatform defaultTargetPlatform immutable protected visibleForTesting Key ValueKey UniqueKey ObjectKey")
UIC = S("Color Offset Size Rect Radius TextAlign FontWeight Locale Brightness TextDirection Canvas Paint Path")
WIDGETS = S("""WidgetsFlutterBinding runApp Widget StatelessWidget StatefulWidget State BuildContext GlobalKey Builder Container Column Row
Stack Positioned Padding Center Align SizedBox Expanded Flexible Spacer Text TextStyle TextSpan RichText Icon IconData Image ImageProvider
AssetImage NetworkImage ListView GridView CustomScrollView SingleChildScrollView ScrollController PageController PageView
SliverGridDelegateWithFixedCrossAxisCount SafeArea Opacity ClipRRect DecoratedBox BoxDecoration BoxShape BorderRadius Border EdgeInsets
Alignment MainAxisAlignment CrossAxisAlignment MainAxisSize BoxFit LinearGradient Navigator WidgetsBinding WidgetsBindingObserver
AppLifecycleState TextEditingController FocusNode Form FormState GestureDetector Visibility AnimatedContainer AnimatedOpacity
TweenAnimationBuilder Tween Curves Wrap CustomPaint CustomPainter ConstrainedBox LayoutBuilder MediaQuery PopScope Directionality
Semantics ListenableBuilder AnimatedBuilder ValueListenableBuilder StreamBuilder FutureBuilder InheritedWidget ClipRect Transform Hero
FadeTransition AnimationController Animation TickerProviderStateMixin SingleTickerProviderStateMixin Curve Interval TextInputType
GridView NeverScrollableScrollPhysics AlwaysScrollableScrollPhysics ScrollPhysics TextOverflow TextAlign ColoredBox IndexedStack
ConnectionState Axis Clip BorderSide RoundedRectangleBorder StadiumBorder CircleBorder Consumer ConstrainedBox FractionallySizedBox AspectRatio Offstage IgnorePointer AbsorbPointer BackdropFilter""")
MATERIAL = S("""MaterialApp Scaffold AppBar ThemeData ColorScheme Colors Icons FilledButton ElevatedButton OutlinedButton TextButton IconButton
FloatingActionButton ListTile SwitchListTile CheckboxListTile ExpansionTile Chip ChoiceChip FilterChip TextField InputDecoration
OutlineInputBorder UnderlineInputBorder CircularProgressIndicator LinearProgressIndicator RefreshIndicator NavigationBar
NavigationDestination SnackBar SnackBarBehavior ScaffoldMessenger AlertDialog SimpleDialog showDialog showModalBottomSheet Divider
VerticalDivider CircleAvatar Material InkWell Ink Card PopupMenuButton PopupMenuItem TabBar Tab TabBarView DefaultTabController
Typography PageTransitionsTheme TextTheme Theme Switch Checkbox Radio Slider ButtonStyle Scrollbar BottomSheet Tooltip TextFormField
SelectableText""")
SERVICES = S("rootBundle Clipboard ClipboardData SystemChrome SystemNavigator SystemUiOverlayStyle HapticFeedback MethodChannel "
             "EventChannel PlatformException TextInputFormatter FilteringTextInputFormatter LengthLimitingTextInputFormatter LogicalKeyboardKey")
CUPERTINO_RX = re.compile(r"^Cupertino\w+$")
D_ASYNC = S("Timer Completer StreamController StreamSubscription StreamTransformer unawaited runZonedGuarded Zone")
D_CONVERT = S("jsonDecode jsonEncode JsonEncoder JsonDecoder LineSplitter Utf8Codec base64Encode base64Decode")
D_MATH = S("Random Point Rectangle")
D_IO = S("File Directory Platform HttpClient Process Socket FileSystemEntity HttpOverrides")
D_TYPED = S("Uint8List ByteData Int32List Float32List ByteBuffer")
D_UI = S("ImageFilter PlatformDispatcher")
RIVERPOD = S("ConsumerStatefulWidget ConsumerWidget ConsumerState WidgetRef ProviderScope Provider ChangeNotifierProvider "
             "StateProvider FutureProvider StreamProvider ProviderContainer")
GOROUTER = S("GoRouter GoRoute GoRouterState ShellRoute StatefulShellRoute")
DIO = S("Dio DioException DioExceptionType Response Options ResponseBody RequestOptions Headers HttpClientAdapter CancelToken FormData Interceptor")
QR = S("QrImageView QrVersions QrEyeStyle QrDataModuleStyle QrErrorCorrectLevel")
URLL = S("launchUrl canLaunchUrl LaunchMode launchUrlString")
FTEST = S("""test testWidgets expect expectLater group setUp tearDown setUpAll tearDownAll find WidgetTester TestWidgetsFlutterBinding
equals isNull isNotNull isTrue isFalse isEmpty isNotEmpty contains containsAll throwsA throwsException isA isNot hasLength closeTo
greaterThan lessThan greaterThanOrEqualTo lessThanOrEqualTo anything predicate completes completion findsOneWidget findsNothing
findsWidgets findsNWidgets pumpEventQueue markTestSkipped fail Matcher""")
CALLS = S("test testWidgets expect expectLater group setUp tearDown setUpAll tearDownAll runApp unawaited runZonedGuarded jsonDecode "
          "jsonEncode base64Encode base64Decode launchUrl canLaunchUrl launchUrlString showDialog showModalBottomSheet pumpEventQueue "
          "markTestSkipped fail predicate completion throwsA isA hasLength closeTo greaterThan lessThan greaterThanOrEqualTo "
          "lessThanOrEqualTo contains containsAll equals debugPrint")
DOT_AFTER = S("find")  # find.text(...) saja

PROV = {
    'package:flutter/widgets.dart': WIDGETS | FOUNDATION | UIC,
    'package:flutter/material.dart': MATERIAL | WIDGETS | FOUNDATION | UIC,
    'package:flutter/cupertino.dart': WIDGETS | FOUNDATION | UIC,
    'package:flutter/foundation.dart': FOUNDATION,
    'package:flutter/services.dart': SERVICES,
    'dart:async': D_ASYNC, 'dart:convert': D_CONVERT, 'dart:math': D_MATH, 'dart:io': D_IO, 'dart:typed_data': D_TYPED,
    'dart:ui': D_UI | UIC,
    'package:flutter_riverpod/flutter_riverpod.dart': RIVERPOD, 'package:go_router/go_router.dart': GOROUTER,
    'package:shared_preferences/shared_preferences.dart': {'SharedPreferences'},
    'package:dio/dio.dart': DIO, 'package:flutter_secure_storage/flutter_secure_storage.dart': {'FlutterSecureStorage', 'AndroidOptions', 'IOSOptions'},
    'package:qr_flutter/qr_flutter.dart': QR, 'package:url_launcher/url_launcher.dart': URLL,
    'package:flutter_test/flutter_test.dart': FTEST,
}
MATH_FUNCS = S("min max sqrt pow sin cos")
CORE = S("""String int double num bool List Map Set Iterable Future Stream Object Exception Error StateError ArgumentError FormatException
UnimplementedError UnsupportedError RangeError DateTime Duration RegExp Uri StackTrace Never Function Type Null Comparable Match Pattern
MapEntry Symbol Record Enum Iterator BigInt Stopwatch StringBuffer Sink FutureOr Runes""")
# Peta: nama -> impor yang boleh menyediakannya
def providers_of(name):
    out = {u for u, names in PROV.items() if name in names}
    if CUPERTINO_RX.match(name): out = {'package:flutter/cupertino.dart'}  # konservatif: selalu minta cupertino
    return out

def strip_code(src):
    src = re.sub(r'/\*.*?\*/', '', src, flags=re.S)
    def keep(m):
        return ' ' + ' '.join(re.findall(r'\$\{[^}]*\}|\$[A-Za-z_]\w*', m.group(0))) + ' '
    src = re.sub(r"'''.*?'''|\"\"\".*?\"\"\"", keep, src, flags=re.S)
    src = re.sub(r"r'[^'\n]*'|r\"[^\"\n]*\"", ' ', src)
    src = re.sub(r"'(?:\\.|[^'\\\n])*'|\"(?:\\.|[^\"\\\n])*\"", keep, src)
    return re.sub(r'//[^\n]*', '', src)

IMPORT_RE = re.compile(r"^(import|export)\s+'([^']+)'(?:\s+as\s+\w+)?((?:\s+(?:show|hide)\s+[\w\s,]+?)?)\s*;", re.M)

def top_symbols(code):
    syms = set()
    for m in re.finditer(r'^(?:abstract |sealed |final |base )?(?:class|mixin|enum|typedef|extension)\s+([A-Za-z]\w*)', code, re.M): syms.add(m.group(1))
    for m in re.finditer(r'^(?:const|final|late final|late)\s[^\n]*', code, re.M):
        for n in re.findall(r'\b([A-Za-z]\w*)\s*=(?![=>])', m.group(0)): syms.add(n)
    for m in re.finditer(r'^(?:String|int|bool|double)\s+([A-Za-z]\w*)\s*=(?![=>])', code, re.M): syms.add(m.group(1))
    for m in re.finditer(r'^late\s+[\w<>?]+\s+([A-Za-z]\w*)\s*;', code, re.M): syms.add(m.group(1))
    for m in re.finditer(r'^(?!class |abstract |enum |mixin |typedef |const |final |late |import |export |part |return |@|extension )[A-Za-z][\w<>?,.\[\] ]*?\s([a-z]\w*)\s*\(', code, re.M): syms.add(m.group(1))
    return {s for s in syms if not s.startswith('_')}

def used(name, code):
    if name in DOT_AFTER: return re.search(r'(?<![\w.$])%s\.' % name, code) is not None
    if name in CALLS: return re.search(r'(?<![\w.$])%s\s*\(' % name, code) is not None
    return re.search(r'(?<![\w.$])%s\b' % name, code) is not None

def main():
    files = sorted(f for d in ('lib', 'test') for f in glob.glob(os.path.join(ROOT, d, '**/*.dart'), recursive=True))
    raw = {f: open(f, encoding='utf-8').read() for f in files}
    code = {f: strip_code(IMPORT_RE.sub('', t)) for f, t in raw.items()}
    syms = {f: top_symbols(c) for f, c in code.items()}
    errors, warns, unknown = [], [], {}
    owner = {}
    for f in files:
        if not f.startswith(os.path.join(ROOT, 'lib')): continue
        for s in syms[f] - {'main'}:
            if s in owner and owner[s] != f: errors.append(f'simbol publik ganda "{s}": {rel(owner[s])} dan {rel(f)}')
            owner[s] = f
    for f in files:
        imports = []  # (uri, kind, shown, hidden, path)
        for m in IMPORT_RE.finditer(raw[f]):
            if m.group(1) != 'import': continue
            uri, clause = m.group(2), (m.group(3) or '').strip()
            names = set(re.findall(r'\w+', clause.split(None, 1)[1])) if clause else None
            path = None
            if uri.startswith('package:nerofy/'): path = os.path.join(ROOT, 'lib', uri[len('package:nerofy/'):])
            elif not uri.startswith(('dart:', 'package:')): path = os.path.normpath(os.path.join(os.path.dirname(f), uri))
            if path is not None and not os.path.exists(path):
                errors.append(f'{rel(f)}: impor ke file yang tidak ada: {uri}'); continue
            imports.append((uri, path, clause.split()[0] if clause else None, names))
        provided = set(syms[f])
        local_types = set(re.findall(r'\b(?:class|mixin|enum|typedef|extension)\s+([A-Za-z]\w*)', code[f]))
        # nama proyek: impor harus menyediakan
        for s, src in owner.items():
            if src == f or not used(s, code[f]): continue
            ok = any(p == src and (mode is None or (mode == 'show' and s in names) or (mode == 'hide' and s not in names)) for _, p, mode, names in imports)
            if not ok and not (f in raw and src == f):
                errors.append(f'{rel(f)}: memakai "{s}" (didefinisikan di {rel(src)}) tanpa impor')
        for _, p, mode, names in imports:   # simbol dari helper non-lib (mis. test/support)
            if p and p not in owner.values() and p in syms: provided |= syms[p]
        # nama SDK/paket yang dikenali
        tracked = set().union(*PROV.values()) | {n for n in code[f] and set(re.findall(r'\bCupertino\w+\b', code[f]))}
        for name in sorted(tracked):
            if name in provided or name in local_types or not used(name, code[f]): continue
            need = providers_of(name)
            have = {u for u, *_ in imports} & need
            if not have: errors.append(f'{rel(f)}: memakai "{name}" tanpa impor yang menyediakannya (salah satu: {", ".join(sorted(need))})')
        # impor tak terpakai
        for uri, p, mode, names in imports:
            if p is not None:
                pool = syms.get(p, set()) if mode != 'show' else set(names)
                if mode == 'hide': pool = pool - names
                if not any(used(s, code[f]) for s in pool): errors.append(f'{rel(f)}: impor tidak terpakai: {uri}')
            elif uri == 'package:go_router/go_router.dart':
                if not (any(used(s, code[f]) for s in GOROUTER) or re.search(r'(?<![\w.$])context\.(go|push|pushReplacement|pop|replace|goNamed|pushNamed)\s*\(', code[f])):
                    errors.append(f'{rel(f)}: impor tidak terpakai: {uri}')
            elif uri in PROV and uri not in ('package:flutter/material.dart', 'package:flutter/widgets.dart', 'package:flutter/foundation.dart'):
                pool = PROV[uri]
                extra = bool(re.search(r'\bCupertino\w+\b', code[f])) if uri == 'package:flutter/cupertino.dart' else False
                if uri == 'dart:math': hit = any(used(s, code[f]) for s in D_MATH) or any(re.search(r'(?<![\w.$])%s\s*\(' % n, code[f]) for n in MATH_FUNCS)
                else: hit = any(used(s, code[f]) for s in pool) or extra
                if not hit: errors.append(f'{rel(f)}: impor tidak terpakai: {uri}')
        # nama tak dikenal (informasi)
        known = provided | local_types | CORE | set().union(*PROV.values())
        for n in set(re.findall(r'(?<![\w.$@])([A-Z][A-Za-z0-9]{2,})\b', code[f])):
            if n in known or n in owner or CUPERTINO_RX.match(n) or n.isupper(): continue
            if any(n in syms.get(p, set()) for _, p, *_ in imports if p): continue
            unknown.setdefault(n, set()).add(rel(f))
    for e in errors: print('GALAT  ', e)
    if unknown:
        print('\nNama tidak ada di tabel (tinjau; bukan galat):')
        for n in sorted(unknown): print(f'  {n}  <- {", ".join(sorted(unknown[n])[:2])}')
    print(f'\nDiperiksa {len(files)} file Dart; galat: {len(errors)}')
    return 1 if errors else 0

def rel(p): return os.path.relpath(p, ROOT)

if __name__ == '__main__':
    sys.exit(main())
