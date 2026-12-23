// Syntly Desk Admin: logowanie i panel urządzeń.
// Plik jest kopiowany do flutter/lib/syntly/ przez syntly/zastosuj.sh i podpinany
// zamiast strony głównej, gdy program działa w trybie „tylko wychodzące” (Syntly Desk Admin).
// Dane pochodzą z API panelu: /api/syntly/* (serwer pilnuje ról i firm; tu tylko ukrywamy przyciski).

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/hbbs/hbbs.dart';
import 'package:flutter_hbb/common/widgets/login.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/user_model.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/window_manager.dart';

// ======================================================================
// Kolory i style
// ======================================================================

class SC {
  static const navy = Color(0xFF0B1D36);
  static const navy2 = Color(0xFF122A47);
  static const primary = Color(0xFF2A6291);
  static const primaryDark = Color(0xFF224E74);
  static const accent = Color(0xFF5AA9E6);
  static const bg = Color(0xFFF4F6F9);
  static const card = Colors.white;
  static const border = Color(0xFFE2E8F0);
  static const borderStrong = Color(0xFFCBD5E1);
  static const rowLine = Color(0xFFEEF2F6);
  static const text = Color(0xFF0B1D36);
  static const text2 = Color(0xFF334155);
  static const muted = Color(0xFF5B6B7F);
  static const navText = Color(0xFFDCE6F0);
  static const green = Color(0xFF1F9D55);
  static const greenBg = Color(0xFFE3F5EA);
  static const greenText = Color(0xFF146C3C);
  static const grey = Color(0xFF94A3B8);
  static const greyBg = Color(0xFFEEF1F5);
  static const greyText = Color(0xFF475569);
  static const selBg = Color(0xFFEAF2FA);
  static const selText = Color(0xFF1D4A6E);
  static const pickedBg = Color(0xFFEEF5FC);
  static const danger = Color(0xFFB42318);
}

const kSyntlyGroupColors = <String>[
  '#2A6291',
  '#7C5CBF',
  '#D97706',
  '#0E9F6E',
  '#DB2777'
];

Color hexColor(String hex, {Color fallback = SC.primary}) {
  final h = hex.replaceAll('#', '');
  if (h.length != 6) return fallback;
  final v = int.tryParse(h, radix: 16);
  if (v == null) return fallback;
  return Color(0xFF000000 | v);
}

ThemeData _syntlyTheme(BuildContext context) {
  final base = ThemeData(
    brightness: Brightness.light,
    useMaterial3: false,
    colorScheme: ColorScheme.fromSeed(
        seedColor: SC.primary, brightness: Brightness.light, primary: SC.primary),
    scaffoldBackgroundColor: SC.bg,
    dividerColor: SC.border,
    fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: SC.text, displayColor: SC.text),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      hintStyle: const TextStyle(color: SC.grey, fontSize: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: SC.borderStrong)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: SC.borderStrong)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: SC.accent, width: 2)),
    ),
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 500)),
  );
}

ButtonStyle _primaryBtn({double height = 40}) => ElevatedButton.styleFrom(
      backgroundColor: SC.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: Size(0, height),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );

ButtonStyle _quietBtn({double height = 40}) => ElevatedButton.styleFrom(
      backgroundColor: SC.greyBg,
      foregroundColor: SC.greyText,
      elevation: 0,
      minimumSize: Size(0, height),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );

ButtonStyle _outlineBtn({double height = 40, bool on = false}) =>
    OutlinedButton.styleFrom(
      foregroundColor: on ? SC.selText : SC.text2,
      backgroundColor: on ? SC.selBg : Colors.white,
      minimumSize: Size(0, height),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      side: BorderSide(color: on ? SC.primary : SC.borderStrong),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );

String plDevices(int n) {
  if (n == 1) return 'urządzenie';
  final a = n % 10, b = n % 100;
  return (a >= 2 && a <= 4 && !(b >= 12 && b <= 14)) ? 'urządzenia' : 'urządzeń';
}

String seenLabel(SDevice d, int now) {
  if (d.online) return 'Teraz';
  if (d.lastOnline <= 0) return 'Nigdy';
  final m = ((now - d.lastOnline) / 60).floor();
  if (m < 1) return 'Przed chwilą';
  if (m < 60) return '$m min temu';
  if (m < 1440) return '${(m / 60).round()} godz. temu';
  if (m < 2880) return 'Wczoraj';
  return '${(m / 1440).round()} dni temu';
}

String formatDeviceId(String id) {
  final s = id.replaceAll(' ', '');
  if (s.length == 9 && int.tryParse(s) != null) {
    return '${s.substring(0, 3)} ${s.substring(3, 6)} ${s.substring(6)}';
  }
  return id;
}

// ======================================================================
// Modele i API
// ======================================================================

class SMe {
  final int id;
  final String username, nickname, email, role, tenantName;
  final int tenantId;
  SMe.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? 0) as int,
        username = (j['username'] ?? '').toString(),
        nickname = (j['nickname'] ?? '').toString(),
        email = (j['email'] ?? '').toString(),
        role = (j['role'] ?? 'technik').toString(),
        tenantName = (j['tenant_name'] ?? '').toString(),
        tenantId = (j['tenant_id'] ?? 0) as int;
  bool get isManager => role == 'admin' || role == 'superadmin';
  bool get isSuper => role == 'superadmin';
  String get displayName => nickname.isNotEmpty ? nickname : username;
  String get roleLabel => role == 'superadmin'
      ? 'Superadministrator Syntly'
      : role == 'admin'
          ? 'Administrator firmy'
          : 'Technik';
}

class SDevice {
  final int rowId, groupId, tenantId, lastOnline;
  final String id, name, alias, hostname, username, os, version, ip;
  final bool online;
  SDevice.fromJson(Map<String, dynamic> j)
      : rowId = (j['row_id'] ?? 0) as int,
        id = (j['id'] ?? '').toString(),
        name = (j['name'] ?? '').toString(),
        alias = (j['alias'] ?? '').toString(),
        hostname = (j['hostname'] ?? '').toString(),
        username = (j['username'] ?? '').toString(),
        os = (j['os'] ?? '').toString(),
        version = (j['version'] ?? '').toString(),
        groupId = (j['group_id'] ?? 0) as int,
        tenantId = (j['tenant_id'] ?? 0) as int,
        lastOnline = (j['last_online_time'] ?? 0) as int,
        online = (j['online'] ?? false) as bool,
        ip = (j['ip'] ?? '').toString();
}

class SGroup {
  final int id, tenantId, count;
  final String name, color;
  SGroup.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? 0) as int,
        name = (j['name'] ?? '').toString(),
        color = (j['color'] ?? '').toString(),
        tenantId = (j['tenant_id'] ?? 0) as int,
        count = (j['count'] ?? 0) as int;
  Color get colorValue => color.isEmpty ? SC.primary : hexColor(color);
}

class SUser {
  final int id, status, tenantId;
  final String username, nickname, email;
  final bool isAdmin;
  final List<int> groupIds;
  SUser.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? 0) as int,
        username = (j['username'] ?? '').toString(),
        nickname = (j['nickname'] ?? '').toString(),
        email = (j['email'] ?? '').toString(),
        isAdmin = (j['is_admin'] ?? false) as bool,
        status = (j['status'] ?? 1) as int,
        tenantId = (j['tenant_id'] ?? 0) as int,
        groupIds = ((j['group_ids'] ?? []) as List).map((e) => e as int).toList();
  bool get enabled => status == 1;
  String get displayName => nickname.isNotEmpty ? nickname : username;
}

class SHistory {
  final int id, type, closeTime;
  final String peerId, peerName, fromPeer, fromName, technician, createdAt;
  SHistory.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? 0) as int,
        peerId = (j['peer_id'] ?? '').toString(),
        peerName = (j['peer_name'] ?? '').toString(),
        fromPeer = (j['from_peer'] ?? '').toString(),
        fromName = (j['from_name'] ?? '').toString(),
        technician = (j['technician'] ?? '').toString(),
        type = (j['type'] ?? 0) as int,
        createdAt = (j['created_at'] ?? '').toString(),
        closeTime = (j['close_time'] ?? 0) as int;
}

class STenant {
  final int id, status, users, devices;
  final String name, remark;
  STenant.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? 0) as int,
        name = (j['name'] ?? '').toString(),
        remark = (j['remark'] ?? '').toString(),
        status = (j['status'] ?? 1) as int,
        users = (j['users'] ?? 0) as int,
        devices = (j['devices'] ?? 0) as int;
}

class SyntlyAuthError implements Exception {}

class SyntlyError implements Exception {
  final String message;
  SyntlyError(this.message);
  @override
  String toString() => message;
}

class SyntlyApi {
  static Future<dynamic> _req(String method, String path, {Object? body}) async {
    final base = await bind.mainGetApiServer();
    if (base.trim().isEmpty) {
      throw SyntlyError('Brak adresu serwera Syntly Desk');
    }
    final uri = Uri.parse('$base/api/syntly$path');
    final headers = getHttpHeaders();
    headers['Content-Type'] = 'application/json';
    final payload = body == null ? null : jsonEncode(body);
    http.Response r;
    try {
      switch (method) {
        case 'POST':
          r = await http.post(uri, headers: headers, body: payload);
          break;
        case 'PUT':
          r = await http.put(uri, headers: headers, body: payload);
          break;
        case 'DELETE':
          r = await http.delete(uri, headers: headers, body: payload);
          break;
        default:
          r = await http.get(uri, headers: headers);
      }
    } catch (e) {
      throw SyntlyError('Brak połączenia z serwerem Syntly Desk');
    }
    if (r.statusCode == 401) throw SyntlyAuthError();
    dynamic data;
    try {
      data = jsonDecode(decode_http_response(r));
    } catch (_) {}
    if (r.statusCode != 200) {
      final msg = (data is Map && data['error'] != null)
          ? data['error'].toString()
          : 'Błąd serwera (${r.statusCode})';
      throw SyntlyError(msg);
    }
    return data;
  }

  static Future<SMe> me() async =>
      SMe.fromJson(Map<String, dynamic>.from(await _req('GET', '/me')));

  static Future<List<SDevice>> devices() async {
    final d = await _req('GET', '/devices');
    return ((d['list'] ?? []) as List)
        .map((e) => SDevice.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<Map<String, dynamic>> groups() async =>
      Map<String, dynamic>.from(await _req('GET', '/groups'));

  static Future<SGroup> createGroup(String name, String color) async =>
      SGroup.fromJson(Map<String, dynamic>.from(
          await _req('POST', '/groups', body: {'name': name, 'color': color})));

  static Future<void> updateGroup(int id, {String? name, String? color}) =>
      _req('PUT', '/groups/$id', body: {
        if (name != null) 'name': name,
        if (color != null) 'color': color
      });

  static Future<void> deleteGroup(int id) => _req('DELETE', '/groups/$id');

  static Future<void> moveDevices(List<int> rowIds, int groupId) => _req(
      'POST', '/devices/move',
      body: {'row_ids': rowIds, 'group_id': groupId});

  static Future<void> renameDevice(int rowId, String alias) =>
      _req('PUT', '/devices/$rowId', body: {'alias': alias});

  static Future<void> deleteDevice(int rowId) => _req('DELETE', '/devices/$rowId');

  static Future<List<SUser>> users() async {
    final d = await _req('GET', '/users');
    return ((d['list'] ?? []) as List)
        .map((e) => SUser.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<void> createUser(Map<String, dynamic> body) =>
      _req('POST', '/users', body: body);

  static Future<void> updateUser(int id, Map<String, dynamic> body) =>
      _req('PUT', '/users/$id', body: body);

  static Future<void> deleteUser(int id) => _req('DELETE', '/users/$id');

  static Future<(List<SHistory>, int)> history(int page, {int size = 50}) async {
    final d = await _req('GET', '/history?page=$page&page_size=$size');
    final list = ((d['list'] ?? []) as List)
        .map((e) => SHistory.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return (list, (d['total'] ?? 0) as int);
  }

  static Future<List<STenant>> tenants() async {
    final d = await _req('GET', '/tenants');
    return ((d['list'] ?? []) as List)
        .map((e) => STenant.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<void> createTenant(Map<String, dynamic> body) =>
      _req('POST', '/tenants', body: body);

  static Future<void> updateTenant(int id, Map<String, dynamic> body) =>
      _req('PUT', '/tenants/$id', body: body);
}

// ======================================================================
// Stan aplikacji
// ======================================================================

enum SPage { devices, connect, history, manage }

const kColDefs = <String, String>{
  'id': 'ID',
  'group': 'Grupa',
  'status': 'Status',
  'seen': 'Ostatnio online',
  'os': 'System',
  'user': 'Użytkownik',
  'ver': 'Wersja',
};
const kColDefaults = <String, bool>{
  'id': false,
  'group': true,
  'status': true,
  'seen': true,
  'os': true,
  'user': false,
  'ver': false,
};

class SyntlyAdminController extends GetxController {
  final me = Rxn<SMe>();
  final devices = <SDevice>[].obs;
  final groups = <SGroup>[].obs;
  final recentIds = <String>[].obs;
  final loading = true.obs;
  final error = ''.obs;
  final now = 0.obs;

  final page = SPage.devices.obs;
  final sel = 'all'.obs; // all | recent | none | g:<id>
  final status = 'all'.obs; // all | on | off
  final query = ''.obs;
  final sortKey = 'name'.obs;
  final sortAsc = true.obs;
  final tiles = false.obs;
  final cols = <String, bool>{}.obs;
  final picked = <int>{}.obs;

  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    cols.assignAll(kColDefaults);
    try {
      final saved = bind.mainGetLocalOption(key: 'syntly-cols');
      if (saved.isNotEmpty) {
        final m = Map<String, dynamic>.from(jsonDecode(saved));
        m.forEach((k, v) {
          if (kColDefs.containsKey(k)) cols[k] = v == true;
        });
      }
      tiles.value = bind.mainGetLocalOption(key: 'syntly-view') == 'tiles';
    } catch (_) {}
    refreshAll();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => refreshDevices());
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }

  void saveView() {
    bind.mainSetLocalOption(key: 'syntly-cols', value: jsonEncode(cols));
    bind.mainSetLocalOption(key: 'syntly-view', value: tiles.value ? 'tiles' : 'list');
  }

  Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
      error.value = '';
    } on SyntlyAuthError {
      await gFFI.userModel.reset(resetOther: true);
    } on SyntlyError catch (e) {
      error.value = e.message;
    } catch (e) {
      error.value = e.toString();
    }
  }

  Future<void> refreshAll() async {
    loading.value = devices.isEmpty;
    await _guard(() async {
      me.value = await SyntlyApi.me();
      await Future.wait([refreshDevices(), refreshGroups(), refreshRecent()]);
    });
    loading.value = false;
  }

  Future<void> refreshDevices() async {
    await _guard(() async {
      devices.assignAll(await SyntlyApi.devices());
      now.value = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      picked.removeWhere((r) => !devices.any((d) => d.rowId == r));
    });
  }

  Future<void> refreshGroups() async {
    await _guard(() async {
      final g = await SyntlyApi.groups();
      groups.assignAll(((g['list'] ?? []) as List)
          .map((e) => SGroup.fromJson(Map<String, dynamic>.from(e))));
      if (sel.value.startsWith('g:') &&
          !groups.any((x) => 'g:${x.id}' == sel.value)) {
        sel.value = 'all';
      }
    });
  }

  Future<void> refreshRecent() async {
    await _guard(() async {
      final (list, _) = await SyntlyApi.history(1, size: 100);
      final ids = <String>[];
      for (final h in list) {
        if (!ids.contains(h.peerId)) ids.add(h.peerId);
        if (ids.length >= 20) break;
      }
      recentIds.assignAll(ids);
    });
  }

  bool get isManager => me.value?.isManager ?? false;

  SGroup? groupById(int id) => groups.firstWhereOrNull((g) => g.id == id);

  String groupName(SDevice d) =>
      d.groupId == 0 ? 'Nieprzypisane' : (groupById(d.groupId)?.name ?? 'Inna grupa');

  Color groupColor(SDevice d) =>
      d.groupId == 0 ? SC.grey : (groupById(d.groupId)?.colorValue ?? SC.grey);

  List<SDevice> scoped() {
    final s = sel.value;
    if (s == 'all') return devices;
    if (s == 'recent') {
      final out = <SDevice>[];
      for (final id in recentIds) {
        final d = devices.firstWhereOrNull((x) => x.id == id);
        if (d != null) out.add(d);
      }
      return out;
    }
    if (s == 'none') return devices.where((d) => d.groupId == 0).toList();
    final gid = int.tryParse(s.substring(2)) ?? -1;
    return devices.where((d) => d.groupId == gid).toList();
  }

  List<SDevice> visible() {
    final q = query.value.trim().toLowerCase();
    final qd = q.replaceAll(' ', '');
    var list = scoped().where((d) {
      if (status.value == 'on' && !d.online) return false;
      if (status.value == 'off' && d.online) return false;
      if (q.isEmpty) return true;
      return d.name.toLowerCase().contains(q) ||
          d.hostname.toLowerCase().contains(q) ||
          (qd.isNotEmpty && d.id.contains(qd));
    }).toList();
    if (sel.value == 'recent' && sortKey.value == 'name' && sortAsc.value) {
      return list; // kolejność ostatnich połączeń
    }
    int cmp(SDevice a, SDevice b) {
      switch (sortKey.value) {
        case 'id':
          return a.id.compareTo(b.id);
        case 'group':
          return groupName(a).toLowerCase().compareTo(groupName(b).toLowerCase());
        case 'status':
          return (a.online ? 0 : 1).compareTo(b.online ? 0 : 1);
        case 'seen':
          return b.lastOnline.compareTo(a.lastOnline);
        case 'os':
          return a.os.compareTo(b.os);
        case 'user':
          return a.username.compareTo(b.username);
        case 'ver':
          return a.version.compareTo(b.version);
        default:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
    }

    list.sort((a, b) => sortAsc.value ? cmp(a, b) : cmp(b, a));
    return list;
  }

  void sortBy(String k) {
    if (sortKey.value == k) {
      sortAsc.value = !sortAsc.value;
    } else {
      sortKey.value = k;
      sortAsc.value = true;
    }
  }

  String get title {
    switch (sel.value) {
      case 'all':
        return 'Wszystkie urządzenia';
      case 'recent':
        return 'Ostatnie połączenia';
      case 'none':
        return 'Nieprzypisane';
    }
    final g = groupById(int.tryParse(sel.value.substring(2)) ?? -1);
    return g?.name ?? 'Grupa';
  }

  Future<String?> move(List<int> rowIds, int groupId) async {
    try {
      await SyntlyApi.moveDevices(rowIds, groupId);
      picked.clear();
      await Future.wait([refreshDevices(), refreshGroups()]);
      return null;
    } on SyntlyError catch (e) {
      return e.message;
    }
  }
}

SyntlyAdminController get _c => Get.find<SyntlyAdminController>();

void _toast(String text, {bool error = false}) {
  showToast(text);
  if (error) debugPrint('Syntly: $text');
}

// ======================================================================
// Korzeń: logowanie albo panel
// ======================================================================

class SyntlyAdminRoot extends StatefulWidget {
  const SyntlyAdminRoot({Key? key}) : super(key: key);

  @override
  State<SyntlyAdminRoot> createState() => _SyntlyAdminRootState();
}

class _SyntlyAdminRootState extends State<SyntlyAdminRoot> {
  bool? _wasLoggedIn;

  Future<void> _fitWindow(bool loggedIn) async {
    if (_wasLoggedIn == loggedIn) return;
    final first = _wasLoggedIn == null;
    _wasLoggedIn = loggedIn;
    try {
      if (await windowManager.isMaximized()) return;
      final size = await windowManager.getSize();
      if (!loggedIn) {
        await windowManager.setSize(const Size(440, 680));
        await windowManager.center();
      } else if (!first || size.width < 1000 || size.height < 640) {
        await windowManager.setSize(Size(max(size.width, 1280), max(size.height, 820)));
        await windowManager.center();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    // Oryginalna strona główna musi działać (niewidoczna): rejestruje stan, którego
    // używają ustawienia, i obsługuje komunikaty z okien połączeń i zasobnika.
    return Stack(fit: StackFit.expand, children: [
      const Offstage(child: DesktopHomePage(key: ValueKey('syntly-hidden-home'))),
      _buildUi(context),
    ]);
  }

  Widget _buildUi(BuildContext context) {
    return Theme(
      data: _syntlyTheme(context),
      child: DefaultTextStyle(
        style: const TextStyle(color: SC.text, fontSize: 14),
        child: Obx(() {
          final loggedIn = gFFI.userModel.userName.value.isNotEmpty;
          WidgetsBinding.instance.addPostFrameCallback((_) => _fitWindow(loggedIn));
          if (!loggedIn) {
            if (Get.isRegistered<SyntlyAdminController>()) {
              Get.delete<SyntlyAdminController>();
            }
            return const SyntlyLoginPage();
          }
          if (!Get.isRegistered<SyntlyAdminController>()) {
            Get.put(SyntlyAdminController());
          }
          return const SyntlyHome();
        }),
      ),
    );
  }
}

// ======================================================================
// Logowanie
// ======================================================================

Widget syntlyLogo({double size = 30, bool onDark = false}) {
  return SizedBox(
    width: size,
    height: size,
    child: Container(
      decoration: BoxDecoration(
          color: Colors.white,
          border: onDark ? null : Border.all(color: SC.border),
          borderRadius: BorderRadius.circular(size * 0.22)),
      padding: EdgeInsets.all(size * 0.14),
      child: SvgPicture.asset('assets/icon.svg'),
    ),
  );
}

class SyntlyLoginPage extends StatefulWidget {
  const SyntlyLoginPage({Key? key}) : super(key: key);

  @override
  State<SyntlyLoginPage> createState() => _SyntlyLoginPageState();
}

class _SyntlyLoginPageState extends State<SyntlyLoginPage> {
  final _user = TextEditingController(
      text: (UserModel.getLocalUserInfo()?['name'] ?? '').toString());
  final _pass = TextEditingController();
  final _passFocus = FocusNode();
  final _userFocus = FocusNode();
  String? _error;
  bool _busy = false;
  bool _showPass = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      (_user.text.isEmpty ? _userFocus : _passFocus).requestFocus();
    });
  }

  Future<void> _login() async {
    if (_busy) return;
    if (_user.text.trim().isEmpty) {
      setState(() => _error = 'Podaj login');
      return;
    }
    if (_pass.text.isEmpty) {
      setState(() => _error = 'Podaj hasło');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final resp = await gFFI.userModel.login(LoginRequest(
          username: _user.text.trim(),
          password: _pass.text,
          id: await bind.mainGetMyId(),
          uuid: await bind.mainGetUuid(),
          autoLogin: true,
          type: HttpType.kAuthReqTypeAccount));
      if (resp.type == HttpType.kAuthResTypeToken && resp.access_token != null) {
        await bind.mainSetLocalOption(key: 'access_token', value: resp.access_token!);
        await bind.mainSetLocalOption(
            key: 'user_info', value: jsonEncode(resp.user ?? {}));
        gFFI.userModel.refreshCurrentUser();
      } else if (resp.type == HttpType.kAuthResTypeEmailCheck) {
        final isEmail = resp.tfa_type == null ||
            resp.tfa_type == HttpType.kAuthResTypeEmailCheck;
        await verificationCodeDialog(resp.user, resp.secret, isEmail);
      } else {
        setState(() => _error = 'Nieoczekiwana odpowiedź serwera');
      }
    } on RequestException catch (e) {
      final msg = e.cause.toString();
      setState(() => _error = msg.isEmpty ? 'Nie udało się zalogować' : _plError(msg));
    } catch (e) {
      setState(() => _error = 'Brak połączenia z serwerem Syntly Desk');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _plError(String msg) {
    final m = msg.toLowerCase();
    if (m.contains('password') || m.contains('hasło') || m.contains('用户名或密码')) {
      return 'Nieprawidłowy login lub hasło';
    }
    if (m.contains('disabled') || m.contains('禁用')) return 'Konto jest zablokowane';
    if (m.contains('too many') || m.contains('ban')) {
      return 'Za dużo nieudanych prób. Spróbuj później.';
    }
    return msg;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 20),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: syntlyLogo(size: 56)),
                  const SizedBox(height: 16),
                  const Text('Zaloguj się',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  const Text('Konto technika Syntly Desk',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: SC.greyText)),
                  const SizedBox(height: 26),
                  const Text('Login lub e-mail',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _user,
                    focusNode: _userFocus,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(hintText: 'np. jan.kowalski'),
                    onSubmitted: (_) => _passFocus.requestFocus(),
                  ),
                  const SizedBox(height: 16),
                  const Text('Hasło',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _pass,
                    focusNode: _passFocus,
                    obscureText: !_showPass,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      suffixIcon: IconButton(
                        tooltip: _showPass ? 'Ukryj hasło' : 'Pokaż hasło',
                        icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility,
                            size: 18, color: SC.muted),
                        onPressed: () => setState(() => _showPass = !_showPass),
                      ),
                    ),
                    onSubmitted: (_) => _login(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                          color: const Color(0xFFFEF3F2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFECDCA))),
                      child: Text(_error!,
                          style: const TextStyle(color: SC.danger, fontSize: 13)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: _primaryBtn(height: 46),
                    onPressed: _busy ? null : _login,
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Text('Zaloguj', style: TextStyle(fontSize: 15)),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                      'Nie masz konta? Konto zakłada administrator Twojej firmy w aplikacji Syntly Desk Admin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: SC.greyText, height: 1.5)),
                  const SizedBox(height: 10),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline, size: 14, color: SC.muted),
                      SizedBox(width: 6),
                      Text('Połączenie szyfrowane · desk.syntly.pl',
                          style: TextStyle(fontSize: 12, color: SC.muted)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ======================================================================
// Panel: menu boczne + strony
// ======================================================================

class SyntlyHome extends StatelessWidget {
  const SyntlyHome({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SC.bg,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Sidebar(),
          Expanded(
            child: Obx(() {
              switch (_c.page.value) {
                case SPage.connect:
                  return const _ConnectPage();
                case SPage.history:
                  return const _HistoryPage();
                case SPage.manage:
                  return _c.isManager ? const _ManagePage() : const _DevicesPage();
                default:
                  return const _DevicesPage();
              }
            }),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar();

  Widget _item(IconData icon, String label, bool on, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: on ? SC.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          hoverColor: Colors.white.withOpacity(0.07),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(children: [
              Icon(icon, size: 20, color: on ? Colors.white : SC.navText),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 15,
                        color: on ? Colors.white : SC.navText,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 216,
      color: SC.navy,
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
      child: Obx(() {
        final p = _c.page.value;
        final me = _c.me.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 22),
              child: Row(children: [
                syntlyLogo(size: 30, onDark: true),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Syntly Desk',
                        style: TextStyle(
                            color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                    Text('Admin', style: TextStyle(color: Color(0xFF9DB3C8), fontSize: 12)),
                  ],
                ),
              ]),
            ),
            _item(Icons.desktop_windows_outlined, 'Urządzenia', p == SPage.devices,
                () => _c.page.value = SPage.devices),
            _item(Icons.swap_horiz, 'Pomoc zdalna', p == SPage.connect,
                () => _c.page.value = SPage.connect),
            _item(Icons.schedule, 'Historia połączeń', p == SPage.history,
                () => _c.page.value = SPage.history),
            if (me?.isManager ?? false)
              _item(Icons.group_outlined, 'Zarządzanie', p == SPage.manage,
                  () => _c.page.value = SPage.manage),
            const Spacer(),
            _item(Icons.settings_outlined, 'Ustawienia', false,
                () => DesktopTabPage.onAddSetting()),
            _item(Icons.help_outline, 'Pomoc', false,
                () => launchUrl(Uri.parse('https://syntly.pl'))),
            const SizedBox(height: 8),
            const Divider(color: Color(0x33FFFFFF), height: 1),
            const SizedBox(height: 10),
            if (me != null) _AccountTile(me: me),
          ],
        );
      }),
    );
  }
}

class _AccountTile extends StatelessWidget {
  final SMe me;
  const _AccountTile({required this.me});

  @override
  Widget build(BuildContext context) {
    final initials = me.displayName.trim().isEmpty
        ? '?'
        : me.displayName
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((s) => s.substring(0, 1).toUpperCase())
            .join();
    return PopupMenuButton<String>(
      tooltip: 'Konto',
      offset: const Offset(0, -90),
      onSelected: (v) async {
        if (v == 'logout') {
          await gFFI.userModel.logOut();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Text('${me.roleLabel}\n${me.tenantName}',
              style: const TextStyle(fontSize: 12, color: SC.muted)),
        ),
        const PopupMenuItem<String>(value: 'logout', child: Text('Wyloguj')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: SC.primary,
            child: Text(initials,
                style: const TextStyle(
                    fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(me.displayName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                Text(me.tenantName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF9DB3C8), fontSize: 12)),
              ],
            ),
          ),
          const Icon(Icons.unfold_more, size: 16, color: Color(0xFF9DB3C8)),
        ]),
      ),
    );
  }
}

// ======================================================================
// Wspólne elementy stron
// ======================================================================

class _PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const _PageHeader({required this.title, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 14),
      decoration: const BoxDecoration(
          color: Colors.white, border: Border(bottom: BorderSide(color: SC.border))),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Text(subtitle!, style: const TextStyle(fontSize: 13, color: SC.muted)),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final err = _c.error.value;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 11),
        decoration: const BoxDecoration(
            color: Colors.white, border: Border(top: BorderSide(color: SC.border))),
        child: Row(children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
                color: err.isEmpty ? SC.green : const Color(0xFFD97706),
                shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
                err.isEmpty
                    ? 'Gotowy do połączenia · szyfrowanie end-to-end'
                    : 'Problem z serwerem: $err',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: SC.text2)),
          ),
          const Text('desk.syntly.pl', style: TextStyle(fontSize: 13, color: SC.muted)),
        ]),
      );
    });
  }
}

Widget _checkbox(bool on, VoidCallback onTap, {String? tooltip}) {
  final box = InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(5),
    child: Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: on ? SC.primary : Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: on ? null : Border.all(color: SC.grey, width: 1.5),
      ),
      child: on ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
    ),
  );
  return Semantics(
    checked: on,
    label: tooltip,
    child: tooltip == null ? box : Tooltip(message: tooltip, child: box),
  );
}

Widget _dot(Color c, {double size = 10}) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)));

Widget _statusPill(bool online) => Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: online ? SC.greenBg : SC.greyBg,
          borderRadius: BorderRadius.circular(999)),
      child: Text(online ? 'Online' : 'Offline',
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: online ? SC.greenText : SC.greyText)),
    );

Widget _deviceIcon(SDevice d, {double size = 36}) {
  final mac = d.os.toLowerCase().contains('mac');
  return Stack(clipBehavior: Clip.none, children: [
    Container(
      width: size,
      height: size,
      decoration:
          BoxDecoration(color: SC.selBg, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Icon(mac ? Icons.laptop_mac : Icons.desktop_windows_outlined,
          size: size * 0.55, color: SC.primary),
    ),
    Positioned(
      right: -3,
      bottom: -3,
      child: Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: d.online ? SC.green : SC.grey,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
      ),
    ),
  ]);
}

void _connect(BuildContext context, SDevice d, {bool files = false}) {
  connect(context, d.id, isFileTransfer: files);
}

// ======================================================================
// Strona: Urządzenia
// ======================================================================

class _DevicesPage extends StatelessWidget {
  const _DevicesPage();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _GroupsPanel(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Obx(() {
                final scoped = _c.scoped();
                final on = scoped.where((d) => d.online).length;
                return _PageHeader(
                  title: _c.title,
                  subtitle: '${scoped.length} ${plDevices(scoped.length)} · $on online',
                  trailing: const _SearchField(),
                );
              }),
              const _Toolbar(),
              const _BulkBar(),
              const Expanded(child: _DeviceArea()),
              const _StatusBar(),
            ],
          ),
        ),
      ],
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField();

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final _ctl = TextEditingController(text: _c.query.value);

  void _submit(String v) {
    final digits = v.replaceAll(' ', '');
    final list = _c.visible();
    if (list.length == 1) {
      _connect(context, list.first);
    } else if (digits.length >= 6 && int.tryParse(digits) != null) {
      connect(context, digits);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 420,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () {
            _ctl.clear();
            _c.query.value = '';
          },
        },
        child: TextField(
          controller: _ctl,
          onChanged: (v) => _c.query.value = v,
          onSubmitted: _submit,
          decoration: InputDecoration(
            hintText: 'Wyszukaj lub wpisz ID i naciśnij Enter',
            prefixIcon: const Icon(Icons.search, size: 18, color: SC.muted),
            suffixIcon: _ctl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Wyczyść',
                    icon: const Icon(Icons.close, size: 16, color: SC.muted),
                    onPressed: () {
                      _ctl.clear();
                      _c.query.value = '';
                      setState(() {});
                    },
                  ),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: SC.borderStrong)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: SC.borderStrong)),
          ),
        ),
      ),
    );
  }
}

// ---------- panel grup ----------

class _GroupsPanel extends StatelessWidget {
  const _GroupsPanel();

  Widget _heading(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 8),
        child: Text(t.toUpperCase(),
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: SC.muted)),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      decoration: const BoxDecoration(
          color: Colors.white, border: Border(right: BorderSide(color: SC.border))),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: Obx(() {
        final manager = _c.isManager;
        final all = _c.devices;
        _c.sel.value; // podświetlenie wybranej grupy
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading('Widoki'),
            _GroupItem(
                keyId: 'all', name: 'Wszystkie urządzenia', count: all.length),
            _GroupItem(
                keyId: 'recent',
                name: 'Ostatnie połączenia',
                count: _c.recentIds.where((id) => all.any((d) => d.id == id)).length),
            if (manager)
              _GroupItem(
                  keyId: 'none',
                  name: 'Nieprzypisane',
                  count: all.where((d) => d.groupId == 0).length,
                  dropGroupId: 0),
            _heading(manager ? 'Klienci' : 'Moje grupy'),
            Expanded(
              child: ListView(
                children: [
                  for (final g in _c.groups)
                    _GroupItem(
                      keyId: 'g:${g.id}',
                      name: g.name,
                      count: all.where((d) => d.groupId == g.id).length,
                      color: g.colorValue,
                      dropGroupId: manager ? g.id : null,
                      group: manager ? g : null,
                    ),
                  if (_c.groups.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                          manager
                              ? 'Nie ma jeszcze grup. Utwórz grupę dla każdej firmy klienta.'
                              : 'Nie masz dostępu do żadnej grupy. Poproś administratora firmy.',
                          style: const TextStyle(fontSize: 12, color: SC.muted, height: 1.5)),
                    ),
                  if (manager) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SC.primary,
                        minimumSize: const Size(0, 42),
                        side: const BorderSide(color: Color(0xFFA9B8C8)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        textStyle:
                            const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Nowa grupa'),
                      onPressed: () => showGroupDialog(context),
                    ),
                  ],
                ],
              ),
            ),
            if (manager)
              const Padding(
                padding: EdgeInsets.fromLTRB(10, 12, 10, 0),
                child: Text(
                    'Nowe urządzenia klientów trafiają do „Nieprzypisane”. Przeciągnij je myszką na grupę.',
                    style: TextStyle(fontSize: 12, color: SC.muted, height: 1.5)),
              ),
          ],
        );
      }),
    );
  }
}

class _GroupItem extends StatelessWidget {
  final String keyId, name;
  final int count;
  final Color? color;
  final int? dropGroupId;
  final SGroup? group;
  const _GroupItem(
      {required this.keyId,
      required this.name,
      required this.count,
      this.color,
      this.dropGroupId,
      this.group});

  @override
  Widget build(BuildContext context) {
    final on = _c.sel.value == keyId;
    Widget tile(bool hover) => Material(
          color: hover
              ? const Color(0xFFD6E8F7)
              : on
                  ? SC.selBg
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              _c.sel.value = keyId;
              _c.page.value = SPage.devices;
            },
            onSecondaryTapDown: group == null
                ? null
                : (e) => _groupMenu(context, group!, e.globalPosition),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(children: [
                if (color != null) ...[_dot(color!), const SizedBox(width: 10)],
                Expanded(
                  child: Text(name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          color: on ? SC.selText : SC.text,
                          fontWeight: on ? FontWeight.w600 : FontWeight.w500)),
                ),
                Text('$count',
                    style: const TextStyle(fontSize: 13, color: SC.muted)),
                if (group != null)
                  SizedBox(
                    width: 26,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      splashRadius: 14,
                      tooltip: 'Opcje grupy',
                      icon: const Icon(Icons.more_vert, size: 16, color: SC.muted),
                      onPressed: () {
                        final box = context.findRenderObject() as RenderBox;
                        final pos = box.localToGlobal(Offset(box.size.width, 20));
                        _groupMenu(context, group!, pos);
                      },
                    ),
                  ),
              ]),
            ),
          ),
        );
    if (dropGroupId == null) return tile(false);
    return DragTarget<List<int>>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) async {
        final err = await _c.move(details.data, dropGroupId!);
        _toast(err ?? 'Przeniesiono do: $name', error: err != null);
      },
      builder: (ctx, cand, _) => tile(cand.isNotEmpty),
    );
  }
}

Future<void> _groupMenu(BuildContext context, SGroup g, Offset pos) async {
  final v = await showMenu<String>(
    context: context,
    position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, pos.dy + 1),
    items: const [
      PopupMenuItem(value: 'edit', child: Text('Zmień nazwę lub kolor')),
      PopupMenuItem(
          value: 'delete',
          child: Text('Usuń grupę', style: TextStyle(color: SC.danger))),
    ],
  );
  if (!context.mounted) return;
  if (v == 'edit') {
    showGroupDialog(context, group: g);
  } else if (v == 'delete') {
    final ok = await _confirm(context, 'Usunąć grupę „${g.name}”?',
        'Urządzenia z tej grupy wrócą do „Nieprzypisane”. Technicy stracą do nich dostęp przez tę grupę.',
        action: 'Usuń grupę', danger: true);
    if (ok != true) return;
    try {
      await SyntlyApi.deleteGroup(g.id);
      await Future.wait([_c.refreshGroups(), _c.refreshDevices()]);
      _toast('Usunięto grupę ${g.name}');
    } on SyntlyError catch (e) {
      _toast(e.message, error: true);
    }
  }
}

Future<bool?> _confirm(BuildContext context, String title, String text,
    {String action = 'OK', bool danger = false}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: SizedBox(
            width: 400,
            child: Text(text, style: const TextStyle(color: SC.greyText, height: 1.5))),
        actions: [
          OutlinedButton(
              style: _outlineBtn(),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Anuluj')),
          ElevatedButton(
              style: danger
                  ? _primaryBtn().copyWith(
                      backgroundColor: const WidgetStatePropertyAll(SC.danger))
                  : _primaryBtn(),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action)),
        ],
      ),
    ),
  );
}

/// Nowa grupa albo edycja istniejącej. [withRowIds]: od razu przenieś te urządzenia.
Future<void> showGroupDialog(BuildContext context,
    {SGroup? group, List<int>? withRowIds}) async {
  final name = TextEditingController(text: group?.name ?? '');
  var color = group != null && group.color.isNotEmpty
      ? group.color
      : kSyntlyGroupColors[_c.groups.length % kSyntlyGroupColors.length];
  var addPicked = withRowIds != null && withRowIds.isNotEmpty;
  String? err;
  var busy = false;
  await showDialog(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: StatefulBuilder(builder: (ctx, setState) {
        Future<void> save() async {
          final n = name.text.trim();
          if (n.isEmpty) {
            setState(() => err = 'Podaj nazwę grupy');
            return;
          }
          setState(() => busy = true);
          try {
            if (group == null) {
              final g = await SyntlyApi.createGroup(n, color);
              if (addPicked) await SyntlyApi.moveDevices(withRowIds!, g.id);
              _c.picked.clear();
              await Future.wait([_c.refreshGroups(), _c.refreshDevices()]);
              _c.sel.value = 'g:${g.id}';
            } else {
              await SyntlyApi.updateGroup(group.id, name: n, color: color);
              await _c.refreshGroups();
            }
            if (ctx.mounted) Navigator.pop(ctx);
          } on SyntlyError catch (e) {
            setState(() {
              err = e.message;
              busy = false;
            });
          }
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(group == null ? 'Nowa grupa' : 'Edytuj grupę',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                    'Jedna grupa = jedna firma klienta. Urządzenia z grupy widzą tylko technicy, którym dasz do niej dostęp.',
                    style: TextStyle(fontSize: 14, color: SC.greyText, height: 1.5)),
                const SizedBox(height: 18),
                const Text('Nazwa grupy',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'np. Przychodnia Zdrowie'),
                  onSubmitted: (_) => save(),
                ),
                const SizedBox(height: 16),
                const Text('Kolor',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(children: [
                  for (final c in kSyntlyGroupColors)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => color = c),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: hexColor(c),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: color == c ? SC.navy : Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(color: SC.borderStrong, spreadRadius: 1)
                            ],
                          ),
                        ),
                      ),
                    ),
                ]),
                if (group == null && withRowIds != null && withRowIds.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(children: [
                    _checkbox(addPicked, () => setState(() => addPicked = !addPicked)),
                    const SizedBox(width: 10),
                    Text('Dodaj zaznaczone (${withRowIds.length}) do nowej grupy',
                        style: const TextStyle(color: SC.text2)),
                  ]),
                ],
                if (err != null) ...[
                  const SizedBox(height: 12),
                  Text(err!, style: const TextStyle(color: SC.danger, fontSize: 13)),
                ],
              ],
            ),
          ),
          actions: [
            OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Anuluj')),
            ElevatedButton(
                style: _primaryBtn(),
                onPressed: busy ? null : save,
                child: Text(group == null ? 'Utwórz grupę' : 'Zapisz')),
          ],
        );
      }),
    ),
  );
}

// ---------- pasek narzędzi ----------

class _Toolbar extends StatelessWidget {
  const _Toolbar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 16, 28, 12),
      child: Obx(() {
        final st = _c.status.value;
        Widget filter(String k, String label) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: OutlinedButton(
                  style: _outlineBtn(on: st == k),
                  onPressed: () => _c.status.value = k,
                  child: Text(label)),
            );
        Widget viewBtn(bool tiles, IconData icon, String label) {
          final on = _c.tiles.value == tiles;
          return Material(
            color: on ? SC.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            child: InkWell(
              borderRadius: BorderRadius.circular(7),
              onTap: () {
                _c.tiles.value = tiles;
                _c.saveView();
              },
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  Icon(icon, size: 16, color: on ? Colors.white : SC.text2),
                  const SizedBox(width: 6),
                  Text(label,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: on ? Colors.white : SC.text2)),
                ]),
              ),
            ),
          );
        }

        return Row(children: [
          filter('all', 'Wszystkie'),
          filter('on', 'Online'),
          filter('off', 'Offline'),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: SC.borderStrong)),
            child: Row(children: [
              viewBtn(false, Icons.format_list_bulleted, 'Lista'),
              viewBtn(true, Icons.grid_view, 'Kafelki'),
            ]),
          ),
          const SizedBox(width: 10),
          const _ColumnsButton(),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Odśwież',
            icon: const Icon(Icons.refresh, color: SC.text2),
            onPressed: () => _c.refreshAll(),
          ),
        ]);
      }),
    );
  }
}

class _ColumnsButton extends StatelessWidget {
  const _ColumnsButton();

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Kolumny',
      offset: const Offset(0, 46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (k) {
        if (k == '_reset') {
          _c.cols.assignAll(kColDefaults);
        } else {
          _c.cols[k] = !(_c.cols[k] ?? false);
        }
        _c.saveView();
      },
      itemBuilder: (_) => [
        const PopupMenuItem<String>(
            enabled: false,
            child: Text('Pokazuj kolumny',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: SC.primary))),
        for (final e in kColDefs.entries)
          PopupMenuItem<String>(
            value: e.key,
            child: Row(children: [
              _checkbox(_c.cols[e.key] ?? false, () {}),
              const SizedBox(width: 12),
              Text(e.value),
            ]),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(value: '_reset', child: Text('Przywróć domyślne')),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: SC.borderStrong)),
        child: const Row(children: [
          Icon(Icons.view_column_outlined, size: 18, color: SC.text),
          SizedBox(width: 8),
          Text('Kolumny', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          SizedBox(width: 4),
          Icon(Icons.expand_more, size: 18, color: SC.text),
        ]),
      ),
    );
  }
}

// ---------- pasek zaznaczenia ----------

class _BulkBar extends StatelessWidget {
  const _BulkBar();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final n = _c.picked.length;
      if (n == 0 || !_c.isManager) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.fromLTRB(28, 0, 28, 12),
        padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
        decoration:
            BoxDecoration(color: SC.navy, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Text('Zaznaczono $n ${plDevices(n)}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          const Spacer(),
          PopupMenuButton<int>(
            tooltip: 'Przenieś do grupy',
            offset: const Offset(0, 44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (gid) async {
              if (gid == -1) {
                showGroupDialog(context, withRowIds: _c.picked.toList());
                return;
              }
              final err = await _c.move(_c.picked.toList(), gid);
              _toast(err ?? 'Przeniesiono', error: err != null);
            },
            itemBuilder: (_) => _moveTargets(null, withNew: true),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                  color: SC.primary, borderRadius: BorderRadius.circular(8)),
              child: const Row(children: [
                Text('Przenieś do grupy',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                SizedBox(width: 6),
                Icon(Icons.expand_more, color: Colors.white, size: 18),
              ]),
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 38),
              side: const BorderSide(color: Color(0x4DFFFFFF)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => _c.picked.clear(),
            child: const Text('Odznacz'),
          ),
        ]),
      );
    });
  }
}

List<PopupMenuEntry<int>> _moveTargets(int? currentGroupId, {bool withNew = false}) {
  final items = <PopupMenuEntry<int>>[];
  if (currentGroupId != 0) {
    items.add(PopupMenuItem<int>(
        value: 0,
        child: Row(children: [
          _dot(SC.grey),
          const SizedBox(width: 10),
          const Text('Nieprzypisane')
        ])));
  }
  for (final g in _c.groups) {
    if (g.id == currentGroupId) continue;
    items.add(PopupMenuItem<int>(
        value: g.id,
        child: Row(children: [
          _dot(g.colorValue),
          const SizedBox(width: 10),
          Flexible(child: Text(g.name, overflow: TextOverflow.ellipsis))
        ])));
  }
  if (withNew) {
    items.add(const PopupMenuDivider());
    items.add(const PopupMenuItem<int>(
        value: -1,
        child: Text('+ Nowa grupa z zaznaczonych',
            style: TextStyle(color: SC.primary, fontWeight: FontWeight.w600))));
  }
  return items;
}

// ---------- lista / kafelki ----------

class _DeviceArea extends StatelessWidget {
  const _DeviceArea();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (_c.loading.value && _c.devices.isEmpty) {
        return const Center(child: CircularProgressIndicator(color: SC.primary));
      }
      // odczyty, żeby Obx odświeżał listę
      _c.sortKey.value;
      _c.sortAsc.value;
      _c.query.value;
      _c.status.value;
      _c.sel.value;
      _c.now.value;
      _c.picked.length;
      _c.cols.length;
      final list = _c.visible();
      if (list.isEmpty) return const _EmptyState();
      return Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 16),
        child: _c.tiles.value ? _DeviceTiles(list: list) : _DeviceTable(list: list),
      );
    });
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final q = _c.query.value.trim();
    String text;
    if (q.isNotEmpty) {
      text = 'Nic nie pasuje do „$q”. Wpisz pełne ID i naciśnij Enter, aby połączyć się z urządzeniem spoza listy.';
    } else if (_c.devices.isEmpty) {
      text = _c.isManager
          ? 'Urządzenie klienta pojawi się tu po pierwszym połączeniu technika z Twojej firmy (ID i hasło z programu Syntly Desk u klienta). Użyj „Pomoc zdalna”.'
          : 'Nie masz jeszcze dostępu do żadnych urządzeń. Poproś administratora firmy o dostęp do grupy.';
    } else if (_c.sel.value == 'recent') {
      text = 'Brak ostatnich połączeń.';
    } else {
      text = _c.isManager
          ? 'Ta grupa jest pusta. Przeciągnij do niej urządzenia z „Nieprzypisane” albo zaznacz je i wybierz „Przenieś do grupy”.'
          : 'Brak urządzeń w tym widoku.';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 16),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 60),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: SC.borderStrong)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Brak urządzeń',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: SC.greyText, height: 1.5)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ColSpec {
  final String key, label;
  final double? width;
  final int flex;
  const _ColSpec(this.key, this.label, {this.width, this.flex = 0});
}

const _colSpecs = <String, _ColSpec>{
  'id': _ColSpec('id', 'ID', width: 120),
  'group': _ColSpec('group', 'Grupa', flex: 12),
  'status': _ColSpec('status', 'Status', width: 92),
  'seen': _ColSpec('seen', 'Ostatnio online', width: 128),
  'os': _ColSpec('os', 'System', flex: 10),
  'user': _ColSpec('user', 'Użytkownik', width: 120),
  'ver': _ColSpec('ver', 'Wersja', width: 76),
};

List<_ColSpec> _visibleCols() {
  final inGroup = _c.sel.value.startsWith('g:');
  return [
    for (final k in kColDefs.keys)
      if ((_c.cols[k] ?? false) && !(k == 'group' && inGroup)) _colSpecs[k]!
  ];
}

Widget _cell(_ColSpec c, Widget child) {
  final w = Padding(padding: const EdgeInsets.only(right: 12), child: child);
  if (c.width != null) return SizedBox(width: c.width, child: w);
  return Expanded(flex: c.flex, child: w);
}

class _DeviceTable extends StatelessWidget {
  final List<SDevice> list;
  const _DeviceTable({required this.list});

  Widget _head(String key, String label) {
    final on = _c.sortKey.value == key;
    return InkWell(
      onTap: () => _c.sortBy(key),
      child: SizedBox(
        height: 44,
        child: Row(children: [
          Flexible(
            child: Text(label.toUpperCase(),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                    color: on ? SC.text : SC.muted)),
          ),
          if (on)
            Icon(_c.sortAsc.value ? Icons.arrow_upward : Icons.arrow_downward,
                size: 13, color: SC.text),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cols = _visibleCols();
    final manager = _c.isManager;
    final allPicked = list.isNotEmpty && list.every((d) => _c.picked.contains(d.rowId));
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SC.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Row(children: [
          SizedBox(
            width: 48,
            child: manager
                ? Center(
                    child: _checkbox(allPicked, () {
                      if (allPicked) {
                        _c.picked.clear();
                      } else {
                        _c.picked.addAll(list.map((d) => d.rowId));
                      }
                    }, tooltip: 'Zaznacz wszystkie'))
                : null,
          ),
          Expanded(flex: 16, child: _head('name', 'Nazwa')),
          for (final c in cols) _cell(c, _head(c.key, c.label)),
          const SizedBox(width: 140),
        ]),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (ctx, i) => _DeviceRow(d: list[i], cols: cols),
          ),
        ),
      ]),
    );
  }
}

Widget _draggable(SDevice d, Widget child) {
  if (!_c.isManager) return child;
  final ids = _c.picked.contains(d.rowId) ? _c.picked.toList() : [d.rowId];
  return Draggable<List<int>>(
    data: ids,
    dragAnchorStrategy: pointerDragAnchorStrategy,
    feedback: Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: SC.navy,
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12)]),
        child: Text(
            ids.length == 1 ? d.name : '${ids.length} ${plDevices(ids.length)}',
            style: const TextStyle(
                color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      ),
    ),
    child: child,
  );
}

class _DeviceRow extends StatelessWidget {
  final SDevice d;
  final List<_ColSpec> cols;
  const _DeviceRow({required this.d, required this.cols});

  Widget _value(String key) {
    switch (key) {
      case 'status':
        return Align(alignment: Alignment.centerLeft, child: _statusPill(d.online));
      case 'group':
        return Row(children: [
          _dot(_c.groupColor(d)),
          const SizedBox(width: 8),
          Flexible(
              child: Text(_c.groupName(d),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: SC.text2))),
        ]);
      default:
        final v = switch (key) {
          'id' => formatDeviceId(d.id),
          'seen' => seenLabel(d, _c.now.value),
          'os' => d.os,
          'user' => d.username,
          'ver' => d.version,
          _ => '',
        };
        return Text(v, overflow: TextOverflow.ellipsis, style: const TextStyle(color: SC.text2));
    }
  }

  @override
  Widget build(BuildContext context) {
    final picked = _c.picked.contains(d.rowId);
    final manager = _c.isManager;
    return _draggable(
      d,
      Material(
        color: picked ? SC.pickedBg : Colors.white,
        child: InkWell(
          hoverColor: const Color(0xFFF7FAFC),
          onDoubleTap: () => _connect(context, d),
          onTap: manager
              ? () => picked ? _c.picked.remove(d.rowId) : _c.picked.add(d.rowId)
              : null,
          onSecondaryTapDown: (e) => _deviceMenu(context, d, e.globalPosition),
          child: Container(
            height: 62,
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
            child: Row(children: [
              SizedBox(
                width: 48,
                child: manager
                    ? Center(
                        child: _checkbox(picked, () {
                        picked ? _c.picked.remove(d.rowId) : _c.picked.add(d.rowId);
                      }, tooltip: 'Zaznacz ${d.name}'))
                    : null,
              ),
              Expanded(
                flex: 16,
                child: Row(children: [
                  _deviceIcon(d),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(d.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('ID ${formatDeviceId(d.id)}',
                            style: const TextStyle(fontSize: 12, color: SC.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                ]),
              ),
              for (final c in cols) _cell(c, _value(c.key)),
              SizedBox(
                width: 140,
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  ElevatedButton(
                    style: d.online ? _primaryBtn(height: 36) : _quietBtn(height: 36),
                    onPressed: () => _connect(context, d),
                    child: const Text('Połącz'),
                  ),
                  Builder(
                    builder: (bctx) => IconButton(
                      tooltip: 'Więcej akcji',
                      splashRadius: 18,
                      icon: const Icon(Icons.more_vert, size: 18, color: SC.muted),
                      onPressed: () {
                        final box = bctx.findRenderObject() as RenderBox;
                        _deviceMenu(bctx, d,
                            box.localToGlobal(Offset(box.size.width, box.size.height)));
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DeviceTiles extends StatelessWidget {
  final List<SDevice> list;
  const _DeviceTiles({required this.list});

  @override
  Widget build(BuildContext context) {
    final manager = _c.isManager;
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 250, mainAxisExtent: 262, crossAxisSpacing: 14, mainAxisSpacing: 14),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final d = list[i];
        final picked = _c.picked.contains(d.rowId);
        return _draggable(
          d,
          GestureDetector(
            onDoubleTap: () => _connect(context, d),
            onSecondaryTapDown: (e) => _deviceMenu(context, d, e.globalPosition),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border(
                  top: BorderSide(color: _c.groupColor(d), width: 4),
                  left: BorderSide(color: picked ? SC.primary : SC.border, width: picked ? 2 : 1),
                  right: BorderSide(color: picked ? SC.primary : SC.border, width: picked ? 2 : 1),
                  bottom: BorderSide(color: picked ? SC.primary : SC.border, width: picked ? 2 : 1),
                ),
              ),
              child: Column(children: [
                Row(children: [
                  if (manager)
                    _checkbox(picked, () {
                      picked ? _c.picked.remove(d.rowId) : _c.picked.add(d.rowId);
                    }, tooltip: 'Zaznacz ${d.name}'),
                  const Spacer(),
                  _statusPill(d.online),
                ]),
                const SizedBox(height: 8),
                _deviceIcon(d, size: 52),
                const SizedBox(height: 10),
                Text(d.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('ID ${formatDeviceId(d.id)} · ${d.os}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: SC.muted)),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _dot(_c.groupColor(d)),
                  const SizedBox(width: 6),
                  Flexible(
                      child: Text(_c.groupName(d),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: SC.text2))),
                ]),
                const SizedBox(height: 4),
                Text('Ostatnio online: ${seenLabel(d, _c.now.value)}',
                    style: const TextStyle(fontSize: 12, color: SC.muted)),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: d.online ? _primaryBtn(height: 40) : _quietBtn(height: 40),
                    onPressed: () => _connect(context, d),
                    child: const Text('Połącz'),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

Future<void> _deviceMenu(BuildContext context, SDevice d, Offset pos) async {
  final manager = _c.isManager;
  final v = await showMenu<String>(
    context: context,
    position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, pos.dy + 1),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    items: [
      const PopupMenuItem(value: 'connect', child: Text('Połącz')),
      const PopupMenuItem(value: 'files', child: Text('Przesyłanie plików')),
      const PopupMenuItem(value: 'copy', child: Text('Kopiuj ID')),
      if (manager) ...[
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'rename', child: Text('Zmień nazwę')),
        const PopupMenuItem(value: 'move', child: Text('Przenieś do grupy…')),
        const PopupMenuDivider(),
        const PopupMenuItem(
            value: 'delete',
            child: Text('Usuń z listy', style: TextStyle(color: SC.danger))),
      ],
    ],
  );
  if (!context.mounted || v == null) return;
  switch (v) {
    case 'connect':
      _connect(context, d);
      break;
    case 'files':
      _connect(context, d, files: true);
      break;
    case 'copy':
      await Clipboard.setData(ClipboardData(text: d.id));
      _toast('Skopiowano ID ${formatDeviceId(d.id)}');
      break;
    case 'rename':
      await _renameDialog(context, d);
      break;
    case 'move':
      final gid = await showMenu<int>(
        context: context,
        position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, pos.dy + 1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        items: _moveTargets(d.groupId),
      );
      if (gid == null) return;
      final err = await _c.move([d.rowId], gid);
      _toast(err ?? 'Przeniesiono ${d.name}', error: err != null);
      break;
    case 'delete':
      final ok = await _confirm(context, 'Usunąć „${d.name}” z listy?',
          'Urządzenie zniknie z listy Twojej firmy. Jeśli program Syntly Desk nadal działa u klienta, urządzenie wróci jako nieprzypisane po następnym połączeniu.',
          action: 'Usuń z listy', danger: true);
      if (ok != true) return;
      try {
        await SyntlyApi.deleteDevice(d.rowId);
        await Future.wait([_c.refreshDevices(), _c.refreshGroups()]);
      } on SyntlyError catch (e) {
        _toast(e.message, error: true);
      }
      break;
  }
}

Future<void> _renameDialog(BuildContext context, SDevice d) async {
  final ctl = TextEditingController(text: d.alias.isNotEmpty ? d.alias : d.name);
  await showDialog(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Zmień nazwę urządzenia',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ID ${formatDeviceId(d.id)} · nazwa komputera: ${d.hostname}',
                style: const TextStyle(fontSize: 13, color: SC.muted)),
            const SizedBox(height: 12),
            TextField(controller: ctl, autofocus: true),
            const SizedBox(height: 6),
            const Text('Zostaw puste, aby używać nazwy komputera.',
                style: TextStyle(fontSize: 12, color: SC.muted)),
          ]),
        ),
        actions: [
          OutlinedButton(
              style: _outlineBtn(),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Anuluj')),
          ElevatedButton(
            style: _primaryBtn(),
            onPressed: () async {
              try {
                await SyntlyApi.renameDevice(d.rowId, ctl.text.trim());
                await _c.refreshDevices();
                if (ctx.mounted) Navigator.pop(ctx);
              } on SyntlyError catch (e) {
                _toast(e.message, error: true);
              }
            },
            child: const Text('Zapisz'),
          ),
        ],
      ),
    ),
  );
}

// ======================================================================
// Strona: Pomoc zdalna (połącz po ID)
// ======================================================================

class _ConnectPage extends StatefulWidget {
  const _ConnectPage();

  @override
  State<_ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<_ConnectPage> {
  final _id = TextEditingController();

  void _go({bool files = false}) {
    final id = _id.text.replaceAll(' ', '');
    if (id.isEmpty) return;
    connect(context, id, isFileTransfer: files);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _PageHeader(
          title: 'Pomoc zdalna',
          subtitle: 'Połącz się z komputerem klienta po ID i haśle z programu Syntly Desk'),
      Expanded(
        child: Center(
          child: Container(
            width: 520,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: SC.border)),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('ID klienta',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: _id,
                autofocus: true,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: 2),
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]'))],
                decoration: const InputDecoration(hintText: '000 000 000'),
                onSubmitted: (_) => _go(),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: ElevatedButton(
                      style: _primaryBtn(height: 46),
                      onPressed: () => _go(),
                      child: const Text('Połącz')),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                    style: _outlineBtn(height: 46),
                    onPressed: () => _go(files: true),
                    child: const Text('Przesyłanie plików')),
              ]),
              const SizedBox(height: 18),
              const Text(
                  'Klient widzi ID i hasło w oknie programu Syntly Desk. Po pierwszym połączeniu urządzenie pojawi się w Twojej liście w „Nieprzypisane”.',
                  style: TextStyle(fontSize: 13, color: SC.greyText, height: 1.5)),
            ]),
          ),
        ),
      ),
      const _StatusBar(),
    ]);
  }
}

// ======================================================================
// Strona: Historia połączeń
// ======================================================================

class _HistoryPage extends StatefulWidget {
  const _HistoryPage();

  @override
  State<_HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<_HistoryPage> {
  final _rows = <SHistory>[];
  int _total = 0;
  int _page = 0;
  bool _busy = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final (list, total) = await SyntlyApi.history(_page + 1);
      _page++;
      _rows.addAll(list);
      _total = total;
      _err = null;
    } on SyntlyError catch (e) {
      _err = e.message;
    } on SyntlyAuthError {
      await gFFI.userModel.reset(resetOther: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  String _duration(SHistory h) {
    if (h.closeTime <= 0) return '—';
    final start = DateTime.tryParse(h.createdAt.replaceFirst(' ', 'T'));
    if (start == null) return '—';
    final secs = h.closeTime - start.millisecondsSinceEpoch ~/ 1000;
    if (secs < 0) return '—';
    if (secs < 60) return '$secs s';
    final m = secs ~/ 60;
    if (m < 60) return '$m min';
    return '${m ~/ 60} godz. ${m % 60} min';
  }

  String _type(int t) => switch (t) {
        1 => 'Pliki',
        2 => 'Kamera',
        3 => 'Terminal',
        4 => 'Tunel',
        _ => 'Pulpit zdalny',
      };

  @override
  Widget build(BuildContext context) {
    final headStyle = const TextStyle(
        fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: SC.muted);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _PageHeader(
        title: 'Historia połączeń',
        subtitle: _total > 0 ? '$_total połączeń' : null,
        trailing: IconButton(
          tooltip: 'Odśwież',
          icon: const Icon(Icons.refresh, color: SC.text2),
          onPressed: () {
            _rows.clear();
            _page = 0;
            _more();
          },
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
          child: Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: SC.border)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(children: [
                  Expanded(flex: 10, child: Text('DATA', style: headStyle)),
                  Expanded(flex: 16, child: Text('URZĄDZENIE', style: headStyle)),
                  Expanded(flex: 12, child: Text('TECHNIK', style: headStyle)),
                  Expanded(flex: 8, child: Text('CZAS', style: headStyle)),
                  Expanded(flex: 8, child: Text('RODZAJ', style: headStyle)),
                ]),
              ),
              Expanded(
                child: _err != null && _rows.isEmpty
                    ? Center(child: Text(_err!, style: const TextStyle(color: SC.danger)))
                    : _rows.isEmpty && !_busy
                        ? const Center(
                            child: Text('Brak połączeń',
                                style: TextStyle(color: SC.muted)))
                        : ListView.builder(
                            itemCount: _rows.length + (_rows.length < _total ? 1 : 0),
                            itemBuilder: (ctx, i) {
                              if (i >= _rows.length) {
                                return Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Center(
                                    child: OutlinedButton(
                                        style: _outlineBtn(),
                                        onPressed: _busy ? null : _more,
                                        child: const Text('Pokaż starsze')),
                                  ),
                                );
                              }
                              final h = _rows[i];
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                decoration: const BoxDecoration(
                                    border: Border(top: BorderSide(color: SC.rowLine))),
                                child: Row(children: [
                                  Expanded(
                                      flex: 10,
                                      child: Text(h.createdAt,
                                          style: const TextStyle(color: SC.text2))),
                                  Expanded(
                                    flex: 16,
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(h.peerName.isEmpty ? '—' : h.peerName,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontWeight: FontWeight.w600)),
                                          Text('ID ${formatDeviceId(h.peerId)}',
                                              style: const TextStyle(
                                                  fontSize: 12, color: SC.muted)),
                                        ]),
                                  ),
                                  Expanded(
                                      flex: 12,
                                      child: Text(
                                          h.technician.isNotEmpty
                                              ? h.technician
                                              : (h.fromName.isNotEmpty ? h.fromName : '—'),
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(color: SC.text2))),
                                  Expanded(
                                      flex: 8,
                                      child: Text(_duration(h),
                                          style: const TextStyle(color: SC.text2))),
                                  Expanded(
                                      flex: 8,
                                      child: Text(_type(h.type),
                                          style: const TextStyle(color: SC.text2))),
                                ]),
                              );
                            },
                          ),
              ),
            ]),
          ),
        ),
      ),
      const _StatusBar(),
    ]);
  }
}

// ======================================================================
// Strona: Zarządzanie (administrator firmy / superadministrator)
// ======================================================================

class _ManagePage extends StatefulWidget {
  const _ManagePage();

  @override
  State<_ManagePage> createState() => _ManagePageState();
}

class _ManagePageState extends State<_ManagePage> {
  List<SUser> _users = [];
  List<STenant> _tenants = [];
  bool _busy = true;
  String? _err;
  String _tab = 'users';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _busy = true);
    try {
      _users = await SyntlyApi.users();
      if (_c.me.value?.isSuper ?? false) _tenants = await SyntlyApi.tenants();
      _err = null;
    } on SyntlyError catch (e) {
      _err = e.message;
    } on SyntlyAuthError {
      await gFFI.userModel.reset(resetOther: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = _c.me.value!;
    Widget tabBtn(String k, String label) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: OutlinedButton(
              style: _outlineBtn(on: _tab == k),
              onPressed: () => setState(() => _tab = k),
              child: Text(label)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _PageHeader(
        title: 'Zarządzanie',
        subtitle: me.isSuper ? 'Syntly · wszystkie firmy' : me.tenantName,
        trailing: ElevatedButton.icon(
          style: _primaryBtn(),
          icon: const Icon(Icons.add, size: 18),
          label: Text(_tab == 'tenants' ? 'Dodaj firmę' : 'Dodaj technika'),
          onPressed: () async {
            final ok = _tab == 'tenants'
                ? await _tenantDialog(context)
                : await _userDialog(context, null);
            if (ok == true) _load();
          },
        ),
      ),
      if (me.isSuper)
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
          child: Row(children: [tabBtn('users', 'Konta'), tabBtn('tenants', 'Firmy')]),
        ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
          child: _busy
              ? const Center(child: CircularProgressIndicator(color: SC.primary))
              : _err != null
                  ? Center(child: Text(_err!, style: const TextStyle(color: SC.danger)))
                  : _tab == 'tenants'
                      ? _tenantsTable()
                      : _usersTable(me),
        ),
      ),
      const _StatusBar(),
    ]);
  }

  Widget _tableBox(List<Widget> header, List<Widget> rows) {
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SC.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(children: header)),
        Expanded(child: ListView(children: rows)),
      ]),
    );
  }

  static const _hs = TextStyle(
      fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: SC.muted);

  Widget _usersTable(SMe me) {
    final groups = {for (final g in _c.groups) g.id: g};
    return _tableBox([
      const Expanded(flex: 14, child: Text('OSOBA', style: _hs)),
      const Expanded(flex: 9, child: Text('ROLA', style: _hs)),
      const Expanded(flex: 16, child: Text('DOSTĘP DO GRUP', style: _hs)),
      const Expanded(flex: 7, child: Text('STATUS', style: _hs)),
      const SizedBox(width: 90),
    ], [
      for (final u in _users)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration:
              const BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
          child: Row(children: [
            Expanded(
              flex: 14,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.displayName + (u.id == me.id ? ' (Ty)' : ''),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(u.email.isNotEmpty ? '${u.username} · ${u.email}' : u.username,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: SC.muted)),
              ]),
            ),
            Expanded(
                flex: 9,
                child: Text(
                    u.isAdmin
                        ? (u.tenantId == 0 ? 'Superadministrator' : 'Administrator')
                        : 'Technik',
                    style: const TextStyle(color: SC.text2))),
            Expanded(
              flex: 16,
              child: u.isAdmin
                  ? const Text('Wszystkie urządzenia firmy',
                      style: TextStyle(color: SC.text2))
                  : u.groupIds.isEmpty
                      ? const Text('Brak dostępu', style: TextStyle(color: SC.danger))
                      : Wrap(spacing: 6, runSpacing: 4, children: [
                          for (final gid in u.groupIds)
                            if (groups[gid] != null)
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                _dot(groups[gid]!.colorValue, size: 8),
                                const SizedBox(width: 4),
                                Text(groups[gid]!.name,
                                    style: const TextStyle(fontSize: 13, color: SC.text2)),
                              ]),
                        ]),
            ),
            Expanded(
              flex: 7,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: u.enabled ? SC.greenBg : const Color(0xFFFEF3F2),
                      borderRadius: BorderRadius.circular(999)),
                  child: Text(u.enabled ? 'Aktywny' : 'Zablokowany',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: u.enabled ? SC.greenText : SC.danger)),
                ),
              ),
            ),
            SizedBox(
              width: 90,
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                IconButton(
                  tooltip: 'Edytuj',
                  icon: const Icon(Icons.edit_outlined, size: 18, color: SC.text2),
                  onPressed: () async {
                    if (await _userDialog(context, u) == true) _load();
                  },
                ),
                if (u.id != me.id)
                  IconButton(
                    tooltip: 'Usuń konto',
                    icon: const Icon(Icons.delete_outline, size: 18, color: SC.danger),
                    onPressed: () async {
                      final ok = await _confirm(context, 'Usunąć konto ${u.displayName}?',
                          'Ta osoba zostanie wylogowana i nie zaloguje się już do Syntly Desk Admin.',
                          action: 'Usuń konto', danger: true);
                      if (ok != true) return;
                      try {
                        await SyntlyApi.deleteUser(u.id);
                        _load();
                      } on SyntlyError catch (e) {
                        _toast(e.message, error: true);
                      }
                    },
                  ),
              ]),
            ),
          ]),
        ),
    ]);
  }

  Widget _tenantsTable() {
    return _tableBox([
      const Expanded(flex: 16, child: Text('FIRMA', style: _hs)),
      const Expanded(flex: 7, child: Text('KONTA', style: _hs)),
      const Expanded(flex: 7, child: Text('URZĄDZENIA', style: _hs)),
      const Expanded(flex: 8, child: Text('STATUS', style: _hs)),
      const SizedBox(width: 130),
    ], [
      for (final t in _tenants)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration:
              const BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
          child: Row(children: [
            Expanded(
                flex: 16,
                child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(flex: 7, child: Text('${t.users}', style: const TextStyle(color: SC.text2))),
            Expanded(flex: 7, child: Text('${t.devices}', style: const TextStyle(color: SC.text2))),
            Expanded(
                flex: 8,
                child: Text(t.status == 1 ? 'Aktywna' : 'Zablokowana',
                    style: TextStyle(color: t.status == 1 ? SC.greenText : SC.danger))),
            SizedBox(
              width: 130,
              child: Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  style: _outlineBtn(height: 34),
                  onPressed: () async {
                    final block = t.status == 1;
                    final ok = await _confirm(
                        context,
                        block ? 'Zablokować firmę ${t.name}?' : 'Odblokować firmę ${t.name}?',
                        block
                            ? 'Wszyscy technicy tej firmy zostaną wylogowani i nie zalogują się, dopóki jej nie odblokujesz.'
                            : 'Technicy tej firmy znów będą mogli się logować.',
                        action: block ? 'Zablokuj' : 'Odblokuj',
                        danger: block);
                    if (ok != true) return;
                    try {
                      await SyntlyApi.updateTenant(t.id, {'status': block ? 2 : 1});
                      _load();
                    } on SyntlyError catch (e) {
                      _toast(e.message, error: true);
                    }
                  },
                  child: Text(t.status == 1 ? 'Zablokuj' : 'Odblokuj'),
                ),
              ),
            ),
          ]),
        ),
    ]);
  }
}

String _randomPassword() {
  const chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  return List.generate(14, (_) => chars[r.nextInt(chars.length)]).join();
}

Widget _label(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 14),
      child: Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    );

Future<bool?> _userDialog(BuildContext context, SUser? u) {
  final nick = TextEditingController(text: u?.nickname ?? '');
  final login = TextEditingController(text: u?.username ?? '');
  final email = TextEditingController(text: u?.email ?? '');
  final pass = TextEditingController();
  var isAdmin = u?.isAdmin ?? false;
  var enabled = u?.enabled ?? true;
  final groupIds = <int>{...?u?.groupIds};
  String? err;
  var busy = false;
  final isSelf = u != null && u.id == _c.me.value?.id;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: StatefulBuilder(builder: (ctx, setState) {
        Future<void> save() async {
          if (u == null && login.text.trim().isEmpty) {
            setState(() => err = 'Podaj login');
            return;
          }
          if (u == null && pass.text.length < 8) {
            setState(() => err = 'Hasło musi mieć co najmniej 8 znaków');
            return;
          }
          setState(() => busy = true);
          try {
            final body = <String, dynamic>{
              'nickname': nick.text.trim(),
              'email': email.text.trim(),
              'is_admin': isAdmin,
              'group_ids': isAdmin ? <int>[] : groupIds.toList(),
            };
            if (u == null) {
              body['username'] = login.text.trim();
              body['password'] = pass.text;
              await SyntlyApi.createUser(body);
            } else {
              body['status'] = enabled ? 1 : 2;
              if (pass.text.isNotEmpty) body['password'] = pass.text;
              await SyntlyApi.updateUser(u.id, body);
            }
            if (ctx.mounted) Navigator.pop(ctx, true);
          } on SyntlyError catch (e) {
            setState(() {
              err = e.message;
              busy = false;
            });
          }
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(u == null ? 'Nowy technik' : 'Edytuj konto',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Imię i nazwisko'),
                  TextField(controller: nick, autofocus: u == null),
                  _label('Login'),
                  TextField(
                      controller: login,
                      enabled: u == null,
                      decoration: const InputDecoration(hintText: 'np. jan.kowalski')),
                  _label('E-mail (opcjonalnie)'),
                  TextField(controller: email),
                  _label(u == null ? 'Hasło' : 'Nowe hasło (zostaw puste, aby nie zmieniać)'),
                  Row(children: [
                    Expanded(child: TextField(controller: pass)),
                    const SizedBox(width: 8),
                    OutlinedButton(
                        style: _outlineBtn(height: 46),
                        onPressed: () => setState(() => pass.text = _randomPassword()),
                        child: const Text('Wygeneruj')),
                  ]),
                  if (pass.text.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                          'Przekaż hasło tej osobie bezpiecznie (np. osobiście lub przez menedżer haseł).',
                          style: TextStyle(fontSize: 12, color: SC.muted)),
                    ),
                  _label('Rola'),
                  if (!isSelf)
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                            style: _outlineBtn(on: !isAdmin),
                            onPressed: () => setState(() => isAdmin = false),
                            child: const Text('Technik')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                            style: _outlineBtn(on: isAdmin),
                            onPressed: () => setState(() => isAdmin = true),
                            child: const Text('Administrator')),
                      ),
                    ])
                  else
                    const Text('Administrator (nie możesz zmienić własnej roli)',
                        style: TextStyle(color: SC.text2)),
                  const SizedBox(height: 6),
                  Text(
                      isAdmin
                          ? 'Administrator widzi wszystkie urządzenia firmy, zarządza grupami i kontami.'
                          : 'Technik widzi i łączy się tylko z urządzeniami z wybranych grup.',
                      style: const TextStyle(fontSize: 12, color: SC.muted)),
                  if (!isAdmin) ...[
                    _label('Dostęp do grup'),
                    if (_c.groups.isEmpty)
                      const Text('Najpierw utwórz grupy w zakładce Urządzenia.',
                          style: TextStyle(color: SC.muted)),
                    for (final g in _c.groups)
                      InkWell(
                        onTap: () => setState(() =>
                            groupIds.contains(g.id) ? groupIds.remove(g.id) : groupIds.add(g.id)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(children: [
                            _checkbox(groupIds.contains(g.id), () {
                              setState(() => groupIds.contains(g.id)
                                  ? groupIds.remove(g.id)
                                  : groupIds.add(g.id));
                            }),
                            const SizedBox(width: 10),
                            _dot(g.colorValue),
                            const SizedBox(width: 8),
                            Text(g.name),
                          ]),
                        ),
                      ),
                  ],
                  if (u != null && !isSelf) ...[
                    _label('Konto'),
                    Row(children: [
                      _checkbox(!enabled, () => setState(() => enabled = !enabled)),
                      const SizedBox(width: 10),
                      const Text('Zablokuj konto (osoba zostanie wylogowana)'),
                    ]),
                  ],
                  if (err != null) ...[
                    const SizedBox(height: 12),
                    Text(err!, style: const TextStyle(color: SC.danger, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Anuluj')),
            ElevatedButton(
                style: _primaryBtn(),
                onPressed: busy ? null : save,
                child: Text(u == null ? 'Utwórz konto' : 'Zapisz')),
          ],
        );
      }),
    ),
  );
}

Future<bool?> _tenantDialog(BuildContext context) {
  final name = TextEditingController();
  final login = TextEditingController();
  final nick = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController(text: _randomPassword());
  String? err;
  var busy = false;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: StatefulBuilder(builder: (ctx, setState) {
        Future<void> save() async {
          setState(() => busy = true);
          try {
            await SyntlyApi.createTenant({
              'name': name.text.trim(),
              'admin_username': login.text.trim(),
              'admin_password': pass.text,
              'admin_nickname': nick.text.trim(),
              'admin_email': email.text.trim(),
            });
            if (ctx.mounted) Navigator.pop(ctx, true);
          } on SyntlyError catch (e) {
            setState(() {
              err = e.message;
              busy = false;
            });
          }
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Nowa firma',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                      'Firma dostaje własne grupy, techników i urządzenia. Nie widzi innych firm.',
                      style: TextStyle(fontSize: 14, color: SC.greyText, height: 1.5)),
                  _label('Nazwa firmy'),
                  TextField(controller: name, autofocus: true),
                  _label('Administrator firmy: imię i nazwisko'),
                  TextField(controller: nick),
                  _label('Login administratora'),
                  TextField(controller: login),
                  _label('E-mail (opcjonalnie)'),
                  TextField(controller: email),
                  _label('Hasło startowe'),
                  Row(children: [
                    Expanded(child: TextField(controller: pass)),
                    const SizedBox(width: 8),
                    OutlinedButton(
                        style: _outlineBtn(height: 46),
                        onPressed: () => setState(() => pass.text = _randomPassword()),
                        child: const Text('Wygeneruj')),
                  ]),
                  if (err != null) ...[
                    const SizedBox(height: 12),
                    Text(err!, style: const TextStyle(color: SC.danger, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Anuluj')),
            ElevatedButton(
                style: _primaryBtn(),
                onPressed: busy ? null : save,
                child: const Text('Utwórz firmę')),
          ],
        );
      }),
    ),
  );
}
