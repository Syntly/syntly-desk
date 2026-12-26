// Syntly Desk (klient): karta „Serwis IT” pod ID i hasłem.
// Pokazuje, która firma obsługuje ten komputer, albo pozwala wpisać kod firmy od serwisu IT.
// Kopiowane do flutter/lib/syntly/ przez syntly/zastosuj.sh. Karta ma stałą wysokość,
// bo okno klienta dopasowuje rozmiar do zawartości tylko przy starcie.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/utils/multi_window_manager.dart';
import 'package:http/http.dart' as http;

const kSyntlyInstallOffered = 'syntly-install-offered';

class SyntlyHostCard extends StatefulWidget {
  const SyntlyHostCard({Key? key}) : super(key: key);

  @override
  State<SyntlyHostCard> createState() => _SyntlyHostCardState();
}

class _SyntlyHostCardState extends State<SyntlyHostCard> {
  String? _tenant; // null = nie wiadomo jeszcze
  bool _assigned = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _refresh());
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerInstall());
  }

  /// Pierwsze uruchomienie bez instalacji (Windows): raz otwiera kreator instalacji.
  Future<void> _offerInstall() async {
    if (!isWindows || bind.isDisableInstallation() || bind.mainIsInstalled()) return;
    if (bind.mainGetLocalOption(key: kSyntlyInstallOffered) == 'Y') return;
    await bind.mainSetLocalOption(key: kSyntlyInstallOffered, value: 'Y');
    await rustDeskWinManager.closeAllSubWindows();
    bind.mainGotoInstall();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    final base = await bind.mainGetApiServer();
    final r = await http
        .post(Uri.parse('$base/api/syntly$path'),
            headers: {'Content-Type': 'application/json'}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 15));
    Map<String, dynamic> j = {};
    try {
      j = Map<String, dynamic>.from(jsonDecode(decode_http_response(r)));
    } catch (_) {}
    if (r.statusCode != 200) {
      throw (j['error'] ?? 'Błąd serwera (${r.statusCode})').toString();
    }
    return j;
  }

  static Future<Map<String, dynamic>> _device() async =>
      {'id': await bind.mainGetMyId(), 'uuid': await bind.mainGetUuid()};

  Future<void> _refresh() async {
    try {
      final j = await _post('/enroll/status', await _device());
      if (!mounted) return;
      setState(() {
        _assigned = j['assigned'] == true;
        _tenant = (j['tenant_name'] ?? '').toString();
      });
    } catch (_) {
      if (mounted && _tenant == null) setState(() => _tenant = '');
    }
  }

  Future<void> _enterCode() async {
    final ctl = TextEditingController();
    String? err;
    var busy = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
        Future<void> save() async {
          setState(() {
            busy = true;
            err = null;
          });
          try {
            final j = await _post('/enroll', {...await _device(), 'code': ctl.text});
            _tenant = (j['tenant_name'] ?? '').toString();
            _assigned = true;
            if (ctx.mounted) Navigator.pop(ctx, true);
          } catch (e) {
            setState(() {
              err = e.toString();
              busy = false;
            });
          }
        }

        return AlertDialog(
          title: const Text('Kod serwisu IT'),
          content: SizedBox(
            width: 320,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(
                  'Wpisz kod, który podał Ci Twój serwis IT. Komputer pojawi się na liście ich urządzeń. '
                  'Połączyć się z nim można dalej tylko po ID i haśle z tego okna.',
                  style: TextStyle(fontSize: 13, height: 1.4)),
              const SizedBox(height: 14),
              TextField(
                controller: ctl,
                autofocus: true,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [_CodeFormatter()],
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 4),
                decoration: const InputDecoration(hintText: 'ABC-123', border: OutlineInputBorder()),
                onSubmitted: (_) => save(),
              ),
              if (err != null) ...[
                const SizedBox(height: 10),
                Text(err!, style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Anuluj')),
            ElevatedButton(onPressed: busy ? null : save, child: const Text('Zapisz')),
          ],
        );
      }),
    );
    if (ok == true && mounted) {
      setState(() {});
      showToast('Komputer przypisany: $_tenant');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color ?? Colors.grey;
    return Container(
      height: 56,
      margin: const EdgeInsets.fromLTRB(20, 4, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withOpacity(0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        Icon(_assigned ? Icons.verified_user_outlined : Icons.support_agent,
            size: 20, color: _assigned ? Colors.green : muted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Serwis IT', style: TextStyle(fontSize: 11, color: muted)),
              Text(
                _tenant == null
                    ? '…'
                    : _assigned
                        ? _tenant!
                        : 'Nie przypisano',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        if (!_assigned && _tenant != null)
          TextButton(onPressed: _enterCode, child: const Text('Wpisz kod')),
      ]),
    );
  }
}

/// Kod firmy: 6 znaków (litery i cyfry), wyświetlany jako „ABC-123”.
class _CodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final cut = raw.length > 6 ? raw.substring(0, 6) : raw;
    final t = cut.length > 3 ? '${cut.substring(0, 3)}-${cut.substring(3)}' : cut;
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}
