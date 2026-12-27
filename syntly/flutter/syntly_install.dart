// Syntly Desk i Syntly Desk Admin: instalator w stylu Syntly (teksty dla klienta albo dla technika).
// Otwiera się przy pierwszym uruchomieniu pliku SyntlyDesk-…-install.exe (mechanizm RustDeska:
// nazwa kończąca się na „install.exe” uruchamia stronę instalacji) albo z przycisku „Zainstaluj”.
// Kopiowane do flutter/lib/syntly/ przez syntly/zastosuj.sh; zastępuje treść InstallPage w obu
// aplikacjach. Sama instalacja to bind.installInstallMe RustDeska (Admin: bez usługi i autostartu).

import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/widgets/install_directory_confirmation.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/syntly/syntly_host.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher_string.dart';
import 'package:window_manager/window_manager.dart';

const _regulaminUrl = 'https://syntly.pl/regulamin';
const _prywatnoscUrl = 'https://syntly.pl/polityka-prywatnosci';

class _IC {
  static bool dark = false;
  static Color get navy => const Color(0xFF0B1D36);
  static Color get accent => const Color(0xFF5AA9E6);
  static Color get primary => dark ? const Color(0xFF3374AD) : const Color(0xFF2A6291);
  static Color get bg => dark ? const Color(0xFF0F1722) : const Color(0xFFF4F6F9);
  static Color get card => dark ? const Color(0xFF162130) : Colors.white;
  static Color get border => dark ? const Color(0xFF263345) : const Color(0xFFE2E8F0);
  static Color get text => dark ? const Color(0xFFE6EDF5) : const Color(0xFF0B1D36);
  static Color get text2 => dark ? const Color(0xFFC3CEDB) : const Color(0xFF334155);
  static Color get muted => dark ? const Color(0xFF8D9DB2) : const Color(0xFF5B6B7F);
  static Color get selBg => dark ? const Color(0xFF1C3550) : const Color(0xFFEAF2FA);
  static Color get green => dark ? const Color(0xFF7BDBA3) : const Color(0xFF146C3C);
}

class SyntlyInstallBody extends StatefulWidget {
  const SyntlyInstallBody({Key? key}) : super(key: key);

  @override
  State<SyntlyInstallBody> createState() => _SyntlyInstallBodyState();
}

class _SyntlyInstallBodyState extends State<SyntlyInstallBody> with WindowListener {
  int _step = 0; // 0 witaj, 1 ustawienia, 2 instalacja
  late final TextEditingController _path;
  bool _desktop = true;
  bool _startMenu = true;
  bool _agree = false;
  bool _busy = false;
  bool _slow = false; // instalacja trwa długo (np. anulowana zgoda administratora)
  Timer? _slowTimer;
  late final bool _update;
  final bool _admin = bind.isOutgoingOnly();

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _path = TextEditingController(text: bind.installInstallPath());
    try {
      final o = jsonDecode(bind.installInstallOptions());
      _startMenu = o['STARTMENUSHORTCUTS'] != '0';
      _desktop = o['DESKTOPSHORTCUTS'] != '0';
    } catch (_) {}
    _update = bind.mainIsInstalled();
    bind.mainSetLocalOption(key: kSyntlyInstallOffered, value: 'Y');
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    windowManager.removeListener(this);
    _path.dispose();
    super.dispose();
  }

  @override
  void onWindowClose() {
    gFFI.close();
    super.onWindowClose();
    windowManager.setPreventClose(false);
    windowManager.close();
  }

  Future<void> _choosePath() async {
    final dir = await FilePicker.platform.getDirectoryPath(initialDirectory: _path.text);
    if (dir != null) {
      final name = await bind.mainGetAppName();
      setState(() => _path.text = p.join(dir, name));
    }
  }

  Future<void> _install() async {
    if (_busy || !_agree) return;
    setState(() => _busy = true);
    try {
      final ok = await confirmInstallDirectory(context, targetPath: _path.text);
      if (!mounted || !ok) return;
      var args = '';
      if (_startMenu) args += ' startmenu';
      if (_desktop) args += ' desktopicon';
      setState(() {
        _step = 2;
        _slow = false;
      });
      _slowTimer?.cancel();
      _slowTimer = Timer(const Duration(seconds: 25), () {
        if (mounted) setState(() => _slow = true);
      });
      // Po udanej instalacji RustDesk sam zamyka ten proces i uruchamia zainstalowany program.
      bind.installInstallMe(options: args, path: _path.text);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------- widoki

  Widget _sidebar() {
    Widget step(int i, String label) {
      final done = _step > i;
      final cur = _step == i;
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cur || done ? _IC.accent : Colors.transparent,
              border: Border.all(color: cur || done ? _IC.accent : const Color(0xFF35506F), width: 1.5),
            ),
            child: done
                ? const Icon(Icons.check, size: 15, color: Colors.white)
                : Text('${i + 1}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cur ? Colors.white : const Color(0xFF8FA5BE))),
          ),
          const SizedBox(width: 12),
          Text(label,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: cur ? FontWeight.w700 : FontWeight.w400,
                  color: cur ? Colors.white : const Color(0xFFB4C3D4))),
        ]),
      );
    }

    return Container(
      width: 240,
      color: _IC.navy,
      padding: const EdgeInsets.fromLTRB(28, 32, 24, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: loadIcon(40)),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Syntly Desk',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
            Text(_admin ? 'Admin · dla techników' : 'Zdalna pomoc IT',
                style: const TextStyle(fontSize: 12, color: Color(0xFF8FA5BE))),
          ]),
        ]),
        const SizedBox(height: 40),
        step(0, 'Witaj'),
        step(1, 'Ustawienia'),
        step(2, _update ? 'Aktualizacja' : 'Instalacja'),
        const Spacer(),
        const Text('syntly.pl', style: TextStyle(fontSize: 12, color: Color(0xFF8FA5BE))),
      ]),
    );
  }

  Widget _primary(String label, VoidCallback? onTap, {IconData? icon}) => SizedBox(
        height: 40,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _IC.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor: _IC.border,
            disabledForegroundColor: _IC.muted,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: onTap,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            if (icon != null) ...[const SizedBox(width: 8), Icon(icon, size: 18)],
          ]),
        ),
      );

  Widget _secondary(String label, VoidCallback? onTap) => SizedBox(
        height: 40,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: _IC.text2,
            side: BorderSide(color: _IC.border),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: onTap,
          child: Text(label, style: const TextStyle(fontSize: 14)),
        ),
      );

  Widget _point(IconData icon, String title, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: _IC.selBg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 19, color: _IC.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _IC.text)),
              const SizedBox(height: 2),
              Text(text, style: TextStyle(fontSize: 13, color: _IC.muted, height: 1.35)),
            ]),
          ),
        ]),
      );

  Widget _welcome() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${_update ? 'Zaktualizuj' : 'Zainstaluj'} $_name',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: _IC.text)),
        const SizedBox(height: 6),
        Text(
            _update
                ? 'Na tym komputerze jest już $_name. Zainstaluję nową wersję w tym samym miejscu, ustawienia zostaną.'
                : (_admin
                    ? 'Aplikacja dla techników: łączysz się z komputerami klientów i zarządzasz urządzeniami firmy.'
                    : 'Program, dzięki któremu Twój serwis IT pomoże Ci zdalnie.'),
            style: TextStyle(fontSize: 14, color: _IC.text2, height: 1.4)),
        const SizedBox(height: 26),
        if (_admin) ...[
          _point(Icons.shield_outlined, 'Logowanie z kodem z telefonu',
              'Konto technika chroni hasło i kod z Google Authenticator.'),
          _point(Icons.north_east, 'Tylko połączenia wychodzące',
              'Łączysz się z klientami, ale nikt nie połączy się z Twoim komputerem.'),
          _point(Icons.devices_outlined, 'Urządzenia Twojej firmy w jednym miejscu',
              'Grupy, historia połączeń i konta techników.'),
        ] else ...[
          _point(Icons.lock_outline, 'Połączenie tylko za Twoją zgodą',
              'Serwis połączy się wyłącznie z ID i hasłem z okna programu.'),
          _point(Icons.visibility_outlined, 'Zawsze widzisz, że ktoś jest połączony',
              'Okno połączenia jest widoczne cały czas i możesz je przerwać jednym kliknięciem.'),
          _point(Icons.delete_outline, 'Odinstalujesz w każdej chwili',
              'Jak każdy program: Ustawienia Windows → Aplikacje.'),
        ],
        const Spacer(),
        Row(children: [
          TextButton(
            onPressed: () => bind.installRunWithoutInstall(),
            child: Text('Uruchom bez instalacji', style: TextStyle(color: _IC.muted)),
          ),
          const Spacer(),
          _primary('Dalej', () => setState(() => _step = 1), icon: Icons.arrow_forward),
        ]),
      ]);

  Widget _check(bool v, ValueChanged<bool> on, Widget label) => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => on(!v),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: v,
                activeColor: _IC.primary,
                side: BorderSide(color: _IC.muted, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                onChanged: (x) => on(x ?? false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 2), child: label)),
          ]),
        ),
      );

  Widget _link(String text, String url) => InkWell(
        onTap: () => launchUrlString(url),
        child: Text(text,
            style: TextStyle(
                fontSize: 13, color: _IC.primary, decoration: TextDecoration.underline, decorationColor: _IC.primary)),
      );

  Widget _settings() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Ustawienia instalacji', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _IC.text)),
        const SizedBox(height: 20),
        Text('Folder instalacji', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _IC.text2)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                  color: _IC.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: _IC.border)),
              child: Row(children: [
                Icon(Icons.folder_outlined, size: 18, color: _IC.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_path.text,
                      overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: _IC.text)),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          _secondary(_update ? 'Bez zmian' : 'Zmień…', _update ? null : _choosePath),
        ]),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _path,
          builder: (_, v, __) => InstallDirectoryWarning(directoryPath: v.text),
        ),
        const SizedBox(height: 18),
        Text('Skróty', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _IC.text2)),
        const SizedBox(height: 4),
        _check(_desktop, (v) => setState(() => _desktop = v),
            Text('Skrót na pulpicie', style: TextStyle(fontSize: 14, color: _IC.text))),
        _check(_startMenu, (v) => setState(() => _startMenu = v),
            Text('Skrót w menu Start', style: TextStyle(fontSize: 14, color: _IC.text))),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
              color: _IC.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: _IC.border)),
          child: _check(
            _agree,
            (v) => setState(() => _agree = v),
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, runSpacing: 2, children: [
              Text('Akceptuję', style: TextStyle(fontSize: 13, color: _IC.text)),
              _link('regulamin', _regulaminUrl),
              Text('i', style: TextStyle(fontSize: 13, color: _IC.text)),
              _link('politykę prywatności', _prywatnoscUrl),
              Text('$_name.', style: TextStyle(fontSize: 13, color: _IC.text)),
            ]),
          ),
        ),
        const Spacer(),
        Row(children: [
          _secondary('Wstecz', () => setState(() => _step = 0)),
          const Spacer(),
          _primary(_update ? 'Zaktualizuj' : 'Zainstaluj', _agree && !_busy ? _install : null,
              icon: Icons.download_rounded),
        ]),
      ]);

  Widget _installing() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_update ? 'Aktualizuję…' : 'Instaluję…',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _IC.text)),
        const SizedBox(height: 8),
        Text('Windows zapyta o zgodę administratora – kliknij „Tak”. Po instalacji $_name uruchomi się sam.',
            style: TextStyle(fontSize: 14, color: _IC.text2, height: 1.4)),
        const SizedBox(height: 28),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(minHeight: 6, color: _IC.primary, backgroundColor: _IC.selBg),
        ),
        const SizedBox(height: 26),
        if (_admin) ...[
          _point(Icons.login, 'Zaloguj się kontem technika',
              'Login i hasło dostajesz od administratora swojej firmy.'),
          _point(Icons.qr_code_2, 'Przy pierwszym logowaniu zeskanujesz kod QR',
              'W Google Authenticator – potem przy każdym logowaniu wpiszesz 6 cyfr.'),
        ] else ...[
          _point(Icons.desktop_windows_outlined, 'Po uruchomieniu zobaczysz ID i hasło',
              'Podaj je serwisowi IT, gdy poprosi o połączenie.'),
          _point(Icons.vpn_key_outlined, 'Masz kod od serwisu IT?',
              'Wpisz go w karcie „Serwis IT” – serwis zobaczy ten komputer na swojej liście.'),
        ],
        const Spacer(),
        if (_slow)
          Row(children: [
            Expanded(
              child: Text('Nic się nie dzieje? Zgoda administratora mogła zostać odrzucona.',
                  style: TextStyle(fontSize: 13, color: _IC.muted)),
            ),
            _secondary('Wróć', () => setState(() => _step = 1)),
          ]),
      ]);

  String get _name => _admin ? 'Syntly Desk Admin' : 'Syntly Desk';

  @override
  Widget build(BuildContext context) {
    _IC.dark = Theme.of(context).brightness == Brightness.dark;
    final Widget content = switch (_step) { 0 => _welcome(), 1 => _settings(), _ => _installing() };
    return Container(
      color: _IC.bg,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _sidebar(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(36, 32, 36, 26),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: KeyedSubtree(key: ValueKey(_step), child: content),
            ),
          ),
        ),
      ]),
    );
  }
}
