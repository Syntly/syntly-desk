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
import 'package:flutter_hbb/common/widgets/setting_widgets.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/utils/multi_window_manager.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/user_model.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/window_manager.dart';

// ======================================================================
// Kolory i style
// ======================================================================

class SC {
  /// Ustawiane w SyntlyAdminRoot z motywu aplikacji (Ustawienia → Motyw).
  static bool dark = false;
  static Color get navy => dark ? const Color(0xFF09111F) : const Color(0xFF0B1D36);
  static Color get navy2 => dark ? const Color(0xFF122A47) : const Color(0xFF122A47);
  static Color get primary => dark ? const Color(0xFF3374AD) : const Color(0xFF2A6291);
  static Color get primaryDark => dark ? const Color(0xFF2A6291) : const Color(0xFF224E74);
  static Color get accent => dark ? const Color(0xFF5AA9E6) : const Color(0xFF5AA9E6);
  static Color get bg => dark ? const Color(0xFF0F1722) : const Color(0xFFF4F6F9);
  static Color get card => dark ? const Color(0xFF162130) : Colors.white;
  static Color get border => dark ? const Color(0xFF263345) : const Color(0xFFE2E8F0);
  static Color get borderStrong => dark ? const Color(0xFF35445A) : const Color(0xFFCBD5E1);
  static Color get rowLine => dark ? const Color(0xFF1E2A3A) : const Color(0xFFEEF2F6);
  static Color get text => dark ? const Color(0xFFE6EDF5) : const Color(0xFF0B1D36);
  static Color get text2 => dark ? const Color(0xFFC3CEDB) : const Color(0xFF334155);
  static Color get muted => dark ? const Color(0xFF8D9DB2) : const Color(0xFF5B6B7F);
  static Color get navText => dark ? const Color(0xFFDCE6F0) : const Color(0xFFDCE6F0);
  static Color get green => dark ? const Color(0xFF2FB36B) : const Color(0xFF1F9D55);
  static Color get greenBg => dark ? const Color(0xFF123A27) : const Color(0xFFE3F5EA);
  static Color get greenText => dark ? const Color(0xFF7BDBA3) : const Color(0xFF146C3C);
  static Color get grey => dark ? const Color(0xFF6B7A90) : const Color(0xFF94A3B8);
  static Color get greyBg => dark ? const Color(0xFF243245) : const Color(0xFFEEF1F5);
  static Color get greyText => dark ? const Color(0xFFA9B5C4) : const Color(0xFF475569);
  static Color get selBg => dark ? const Color(0xFF1C3550) : const Color(0xFFEAF2FA);
  static Color get selText => dark ? const Color(0xFFA6CDF0) : const Color(0xFF1D4A6E);
  static Color get pickedBg => dark ? const Color(0xFF1A2E47) : const Color(0xFFEEF5FC);
  static Color get danger => dark ? const Color(0xFFF97066) : const Color(0xFFB42318);
  static Color get errBg => dark ? const Color(0xFF3A1D1B) : const Color(0xFFFEF3F2);
  static Color get errBorder => dark ? const Color(0xFF6B2C28) : const Color(0xFFFECDCA);
  static Color get dropHover => dark ? const Color(0xFF24476B) : const Color(0xFFD6E8F7);
  static Color get rowHover => dark ? const Color(0xFF1B2838) : const Color(0xFFF7FAFC);
  static Color get dashed => dark ? const Color(0xFF4A5B72) : const Color(0xFFA9B8C8);
}

const kSyntlyGroupColors = <String>[
  // pierwsze pięć jak dotąd (istniejące grupy zachowują kolory)
  '#2A6291', '#7C5CBF', '#D97706', '#0E9F6E', '#DB2777',
  '#0EA5E9', '#4F46E5', '#9333EA', '#C026D3', '#E11D48',
  '#DC2626', '#EA580C', '#CA8A04', '#65A30D', '#16A34A',
  '#0D9488', '#0891B2', '#475569', '#78716C', '#0B1D36',
];

Color hexColor(String hex, {Color? fallback}) {
  final h = hex.replaceAll('#', '');
  if (h.length != 6) return fallback ?? SC.primary;
  final v = int.tryParse(h, radix: 16);
  if (v == null) return fallback ?? SC.primary;
  return Color(0xFF000000 | v);
}

ThemeData _syntlyTheme(BuildContext context) {
  final b = SC.dark ? Brightness.dark : Brightness.light;
  final base = ThemeData(
    brightness: b,
    useMaterial3: false,
    colorScheme: ColorScheme.fromSeed(
        seedColor: SC.primary, brightness: b, primary: SC.primary, surface: SC.card),
    scaffoldBackgroundColor: SC.bg,
    canvasColor: SC.card,
    cardColor: SC.card,
    dialogBackgroundColor: SC.card,
    popupMenuTheme: PopupMenuThemeData(color: SC.card, textStyle: TextStyle(color: SC.text)),
    dividerColor: SC.border,
    fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: SC.text, displayColor: SC.text),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: SC.card,
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      hintStyle: TextStyle(color: SC.grey, fontSize: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: SC.borderStrong)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: SC.borderStrong)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: SC.accent, width: 2)),
    ),
    tooltipTheme: TooltipThemeData(waitDuration: Duration(milliseconds: 500)),
  );
}

ButtonStyle _primaryBtn({double height = 40}) => ElevatedButton.styleFrom(
      backgroundColor: SC.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      minimumSize: Size(0, height),
      padding: EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );

ButtonStyle _quietBtn({double height = 40}) => ElevatedButton.styleFrom(
      backgroundColor: SC.greyBg,
      foregroundColor: SC.greyText,
      elevation: 0,
      minimumSize: Size(0, height),
      padding: EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      textStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );

ButtonStyle _outlineBtn({double height = 40, bool on = false}) =>
    OutlinedButton.styleFrom(
      foregroundColor: on ? SC.selText : SC.text2,
      backgroundColor: on ? SC.selBg : SC.card,
      minimumSize: Size(0, height),
      padding: EdgeInsets.symmetric(horizontal: 14),
      side: BorderSide(color: on ? SC.primary : SC.borderStrong),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      textStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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
  final bool isAdmin, mfa;
  final List<int> groupIds;
  SUser.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? 0) as int,
        username = (j['username'] ?? '').toString(),
        nickname = (j['nickname'] ?? '').toString(),
        email = (j['email'] ?? '').toString(),
        isAdmin = (j['is_admin'] ?? false) as bool,
        mfa = (j['mfa'] ?? false) as bool,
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
  final int id, status, users, devices, supportUntil;
  final String name, remark, enrollCode;
  final List<Map<String, dynamic>> admins;
  STenant.fromJson(Map<String, dynamic> j)
      : id = (j['id'] ?? 0) as int,
        name = (j['name'] ?? '').toString(),
        remark = (j['remark'] ?? '').toString(),
        status = (j['status'] ?? 1) as int,
        users = (j['users'] ?? 0) as int,
        devices = (j['devices'] ?? 0) as int,
        supportUntil = (j['support_until'] ?? 0) as int,
        enrollCode = (j['enroll_code'] ?? '').toString(),
        admins = ((j['admins'] ?? []) as List).map((e) => Map<String, dynamic>.from(e)).toList();
  bool get supportActive => supportUntil > DateTime.now().millisecondsSinceEpoch ~/ 1000;
}

String _untilLabel(int until) {
  final d = DateTime.fromMillisecondsSinceEpoch(until * 1000);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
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

  static Future<(List<Map<String, dynamic>>, int)> page(String path, int page,
      {int size = 50}) async {
    final sep = path.contains('?') ? '&' : '?';
    final d = await _req('GET', '$path${sep}page=$page&page_size=$size');
    final list = ((d['list'] ?? []) as List).map((e) => Map<String, dynamic>.from(e)).toList();
    return (list, (d['total'] ?? 0) as int);
  }

  static Future<Map<String, dynamic>> deviceDetail(int rowId) async =>
      Map<String, dynamic>.from(await _req('GET', '/devices/$rowId'));

  static Future<void> changePassword(String oldPass, String newPass) => _req('POST', '/me/password',
      body: {'old_password': oldPass, 'new_password': newPass});

  static Future<Map<String, dynamic>> company() async =>
      Map<String, dynamic>.from(await _req('GET', '/company'));

  static Future<Map<String, dynamic>> regenerateCode() async =>
      Map<String, dynamic>.from(await _req('POST', '/company/code', body: {}));

  static Future<Map<String, dynamic>> setSupport(int hours) async =>
      Map<String, dynamic>.from(await _req('POST', '/company/support', body: {'hours': hours}));

  static Future<void> adminSupport(int tenantId, int userId, Map<String, dynamic> body) =>
      _req('PUT', '/tenants/$tenantId/admins/$userId', body: body);

  static Future<void> assignTenant(int rowId, int tenantId) =>
      _req('PUT', '/devices/$rowId/tenant', body: {'tenant_id': tenantId});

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

enum SPage { devices, connect, history, manage, settings }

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
    _timer = Timer.periodic(Duration(seconds: 20), (_) => refreshDevices());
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerInstall());
  }

  /// Pierwsze uruchomienie bez instalacji (Windows): raz otwiera kreator instalacji Admina.
  Future<void> _offerInstall() async {
    if (!_syntlyCanInstall()) return;
    if (bind.mainGetLocalOption(key: _kInstallOffered) == 'Y') return;
    await _syntlyGoInstall();
  }

  Future<void> _fitWindow(bool loggedIn) async {
    if (_wasLoggedIn == loggedIn) return;
    final first = _wasLoggedIn == null;
    _wasLoggedIn = loggedIn;
    try {
      if (await windowManager.isMaximized()) return;
      final size = await windowManager.getSize();
      if (!loggedIn) {
        await windowManager.setSize(Size(440, 680));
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
      Offstage(child: DesktopHomePage(key: ValueKey('syntly-hidden-home'))),
      _buildUi(context),
    ]);
  }

  Widget _buildUi(BuildContext context) {
    SC.dark = Theme.of(context).brightness == Brightness.dark;
    return KeyedSubtree(key: ValueKey('syntly-theme-${SC.dark}'), child: _themed(context));
  }

  Widget _themed(BuildContext context) {
    return Theme(
      data: _syntlyTheme(context),
      child: DefaultTextStyle(
        style: TextStyle(color: SC.text, fontSize: 14),
        child: Obx(() {
          final loggedIn = gFFI.userModel.userName.value.isNotEmpty;
          WidgetsBinding.instance.addPostFrameCallback((_) => _fitWindow(loggedIn));
          if (!loggedIn) {
            if (Get.isRegistered<SyntlyAdminController>()) {
              Get.delete<SyntlyAdminController>();
            }
            return SyntlyLoginPage();
          }
          if (!Get.isRegistered<SyntlyAdminController>()) {
            Get.put(SyntlyAdminController());
          }
          return SyntlyHome();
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
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  String? _error;
  bool _busy = false;
  bool _showPass = false;
  // MFA: 'password' → 'code' (kod z aplikacji) albo 'setup' (pierwsze logowanie: kod QR)
  String _step = 'password';
  String _challenge = '';
  String _otpauth = '';
  String _key = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      (_user.text.isEmpty ? _userFocus : _passFocus).requestFocus();
    });
  }

  Future<Map<String, dynamic>> _post(Map<String, dynamic> body) async {
    final base = await bind.mainGetApiServer();
    final r = await http.post(Uri.parse('$base/api/login'),
        headers: {'Content-Type': 'application/json'}, body: jsonEncode(body));
    final j = Map<String, dynamic>.from(jsonDecode(decode_http_response(r)));
    if (r.statusCode != 200 || j['error'] != null) {
      throw RequestException(r.statusCode, (j['error'] ?? '').toString());
    }
    return j;
  }

  Future<Map<String, dynamic>> _device() async => {
        'id': await bind.mainGetMyId(),
        'uuid': await bind.mainGetUuid(),
        'autoLogin': true,
        'deviceInfo': {'os': '', 'type': 'client', 'name': ''},
      };

  Future<void> _handle(Map<String, dynamic> j) async {
    final type = (j['type'] ?? '').toString();
    if (type == HttpType.kAuthResTypeToken && j['access_token'] != null) {
      await bind.mainSetLocalOption(key: 'access_token', value: j['access_token'].toString());
      await bind.mainSetLocalOption(key: 'user_info', value: jsonEncode(j['user'] ?? {}));
      gFFI.userModel.refreshCurrentUser();
      return;
    }
    if (type == 'syntly_mfa_setup') {
      setState(() {
        _step = 'setup';
        _challenge = (j['secret'] ?? '').toString();
        _otpauth = (j['otpauth'] ?? '').toString();
        _key = (j['key'] ?? '').toString();
        _code.clear();
      });
    } else if (type == HttpType.kAuthResTypeEmailCheck) {
      setState(() {
        _step = 'code';
        _challenge = (j['secret'] ?? '').toString();
        _code.clear();
      });
    } else {
      setState(() => _error = 'Nieoczekiwana odpowiedź serwera');
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _codeFocus.requestFocus());
  }

  Future<void> _run(Future<void> Function() f) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } on RequestException catch (e) {
      final msg = e.cause.toString();
      setState(() => _error = msg.isEmpty ? 'Nie udało się zalogować' : _plError(msg));
    } catch (e) {
      setState(() => _error = 'Brak połączenia z serwerem Syntly Desk');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _login() async {
    if (_user.text.trim().isEmpty) {
      setState(() => _error = 'Podaj login');
      return;
    }
    if (_pass.text.isEmpty) {
      setState(() => _error = 'Podaj hasło');
      return;
    }
    await _run(() async {
      final j = await _post({
        'username': _user.text.trim(),
        'password': _pass.text,
        'type': HttpType.kAuthReqTypeAccount,
        ...await _device(),
      });
      await _handle(j);
    });
  }

  Future<void> _verify() async {
    final code = _code.text.replaceAll(' ', '');
    if (code.length != 6) {
      setState(() => _error = 'Wpisz 6 cyfr z aplikacji');
      return;
    }
    await _run(() async {
      try {
        final j = await _post({
          'username': _user.text.trim(),
          'secret': _challenge,
          'tfaCode': code,
          'type': HttpType.kAuthReqTypeEmailCode,
          ...await _device(),
        });
        await _handle(j);
      } on RequestException catch (e) {
        if (e.cause.toString().contains('wygasła') || e.cause.toString().contains('Za dużo')) {
          _backToPassword();
        } else {
          _code.clear();
          WidgetsBinding.instance.addPostFrameCallback((_) => _codeFocus.requestFocus());
        }
        rethrow;
      }
    });
  }

  void _backToPassword() {
    setState(() {
      _step = 'password';
      _challenge = '';
      _otpauth = '';
      _key = '';
      _code.clear();
      _pass.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _passFocus.requestFocus());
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

  Widget _errorBox() => Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
            color: SC.errBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: SC.errBorder)),
        child: Text(_error!, style: TextStyle(color: SC.danger, fontSize: 13)),
      );

  Widget _codeField() => OtpBoxes(
        controller: _code,
        focusNode: _codeFocus,
        error: _error != null,
        enabled: !_busy,
        onCompleted: _verify,
      );

  Widget _submit(String label, VoidCallback onTap) => ElevatedButton(
        style: _primaryBtn(height: 46),
        onPressed: _busy ? null : onTap,
        child: _busy
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(label, style: TextStyle(fontSize: 15)),
      );

  Widget _iconBadge(IconData icon) => Center(
        child: Container(
          width: 56,
          height: 56,
          decoration:
              BoxDecoration(color: SC.selBg, borderRadius: BorderRadius.circular(16)),
          child: Icon(icon, size: 28, color: SC.primary),
        ),
      );

  Widget _codeStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _iconBadge(Icons.phonelink_lock),
          SizedBox(height: 16),
          Text('Kod weryfikacyjny',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          Text('Wpisz 6-cyfrowy kod z aplikacji Google Authenticator na telefonie (konto „Syntly Desk”).',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: SC.greyText, height: 1.5)),
          SizedBox(height: 22),
          _codeField(),
          if (_error != null) ...[SizedBox(height: 12), _errorBox()],
          SizedBox(height: 18),
          _submit('Potwierdź', _verify),
          SizedBox(height: 10),
          TextButton(onPressed: _busy ? null : _backToPassword, child: Text('Wróć do logowania')),
          SizedBox(height: 18),
          Text('Zgubiłeś telefon? Administrator Twojej firmy może zresetować weryfikację w Zarządzanie → Konta.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: SC.greyText, height: 1.5)),
        ],
      );

  String _groupedKey() {
    final b = StringBuffer();
    for (var i = 0; i < _key.length; i++) {
      if (i > 0 && i % 4 == 0) b.write(' ');
      b.write(_key[i]);
    }
    return b.toString();
  }

  Widget _setupStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Włącz weryfikację dwuetapową',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          Text('To jednorazowa konfiguracja. Od teraz przy każdym logowaniu podasz też kod z telefonu.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: SC.greyText, height: 1.5)),
          SizedBox(height: 16),
          Text('1. Zainstaluj na telefonie Google Authenticator (lub Microsoft Authenticator).',
              style: TextStyle(fontSize: 13, color: SC.text2, height: 1.5)),
          SizedBox(height: 4),
          Text('2. W aplikacji wybierz „+” → „Zeskanuj kod QR”.',
              style: TextStyle(fontSize: 13, color: SC.text2, height: 1.5)),
          SizedBox(height: 12),
          Center(
            child: Container(
              padding: EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: SC.border)),
              child: QrImageView(
                data: _otpauth,
                version: QrVersions.auto,
                size: 180,
                backgroundColor: Colors.white,
                gapless: false,
              ),
            ),
          ),
          SizedBox(height: 10),
          Text('Nie możesz zeskanować? Wpisz klucz ręcznie:',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: SC.muted)),
          SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: SelectableText(_groupedKey(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 1, color: SC.text)),
            ),
            IconButton(
              tooltip: 'Kopiuj klucz',
              icon: Icon(Icons.copy, size: 16, color: SC.muted),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _key));
                showToast('Skopiowano klucz');
              },
            ),
          ]),
          SizedBox(height: 8),
          Text('3. Wpisz 6-cyfrowy kod, który pokazała aplikacja:',
              style: TextStyle(fontSize: 13, color: SC.text2, height: 1.5)),
          SizedBox(height: 8),
          _codeField(),
          if (_error != null) ...[SizedBox(height: 12), _errorBox()],
          SizedBox(height: 16),
          _submit('Włącz i zaloguj', _verify),
          SizedBox(height: 6),
          TextButton(onPressed: _busy ? null : _backToPassword, child: Text('Wróć do logowania')),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SC.card,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: EdgeInsets.fromLTRB(32, 28, 32, 20),
            child: _step == 'code'
                ? _codeStep()
                : _step == 'setup'
                    ? _setupStep()
                    : _passwordStep(),
          ),
        ),
      ),
    );
  }

  Widget _passwordStep() {
    return AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: syntlyLogo(size: 56)),
                  SizedBox(height: 16),
                  Text('Zaloguj się',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                  SizedBox(height: 6),
                  Text('Konto technika Syntly Desk',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: SC.greyText)),
                  SizedBox(height: 26),
                  Text('Login lub e-mail',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  SizedBox(height: 6),
                  TextField(
                    controller: _user,
                    focusNode: _userFocus,
                    autofillHints: [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(hintText: 'np. jan.kowalski'),
                    onSubmitted: (_) => _passFocus.requestFocus(),
                  ),
                  SizedBox(height: 16),
                  Text('Hasło',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  SizedBox(height: 6),
                  TextField(
                    controller: _pass,
                    focusNode: _passFocus,
                    obscureText: !_showPass,
                    autofillHints: [AutofillHints.password],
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
                    SizedBox(height: 12),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                          color: SC.errBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: SC.errBorder)),
                      child: Text(_error!,
                          style: TextStyle(color: SC.danger, fontSize: 13)),
                    ),
                  ],
                  SizedBox(height: 20),
                  ElevatedButton(
                    style: _primaryBtn(height: 46),
                    onPressed: _busy ? null : _login,
                    child: _busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : Text('Zaloguj', style: TextStyle(fontSize: 15)),
                  ),
                  SizedBox(height: 28),
                  Text(
                      'Nie masz konta? Konto zakłada administrator Twojej firmy w aplikacji Syntly Desk Admin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: SC.greyText, height: 1.5)),
                  SizedBox(height: 10),
                  Row(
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
          _Sidebar(),
          Expanded(
            child: Obx(() {
              switch (_c.page.value) {
                case SPage.connect:
                  return _ConnectPage();
                case SPage.history:
                  return _HistoryPage();
                case SPage.manage:
                  return _c.isManager ? _ManagePage() : _DevicesPage();
                case SPage.settings:
                  return _SettingsPage();
                default:
                  return _DevicesPage();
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
      padding: EdgeInsets.only(bottom: 4),
      child: Material(
        color: on ? SC.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          hoverColor: Colors.white.withOpacity(0.07),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(children: [
              Icon(icon, size: 20, color: on ? Colors.white : SC.navText),
              SizedBox(width: 12),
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
      padding: EdgeInsets.fromLTRB(12, 18, 12, 14),
      child: Obx(() {
        final p = _c.page.value;
        final me = _c.me.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(8, 4, 8, 22),
              child: Row(children: [
                syntlyLogo(size: 30, onDark: true),
                SizedBox(width: 10),
                Column(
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
            _item(Icons.schedule, 'Historia', p == SPage.history,
                () => _c.page.value = SPage.history),
            if (me?.isManager ?? false)
              _item(Icons.group_outlined, 'Zarządzanie', p == SPage.manage,
                  () => _c.page.value = SPage.manage),
            Spacer(),
            _item(Icons.settings_outlined, 'Ustawienia', p == SPage.settings,
                () => _c.page.value = SPage.settings),
            _item(Icons.help_outline, 'Pomoc', false,
                () => launchUrl(Uri.parse('https://syntly.pl'))),
            SizedBox(height: 8),
            Divider(color: Color(0x33FFFFFF), height: 1),
            SizedBox(height: 10),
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
      offset: Offset(0, -90),
      onSelected: (v) async {
        if (v == 'logout') {
          await gFFI.userModel.logOut();
        } else if (v == 'password') {
          await _passwordDialog(context);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Text('${me.roleLabel}\n${me.tenantName}',
              style: TextStyle(fontSize: 12, color: SC.muted)),
        ),
        PopupMenuItem<String>(value: 'password', child: Text('Zmień hasło')),
        PopupMenuItem<String>(value: 'logout', child: Text('Wyloguj')),
      ],
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: SC.primary,
            child: Text(initials,
                style: TextStyle(
                    fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(me.displayName,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                Text(me.tenantName,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Color(0xFF9DB3C8), fontSize: 12)),
              ],
            ),
          ),
          Icon(Icons.unfold_more, size: 16, color: Color(0xFF9DB3C8)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ustawienia (własna strona Syntly; reszta opcji RustDeska w „Zaawansowane”)
// ---------------------------------------------------------------------------

class _SettingsPage extends StatefulWidget {
  const _SettingsPage();

  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> {
  String _version = '';
  List<List<String>> _langs = [];

  @override
  void initState() {
    super.initState();
    () async {
      final v = await bind.mainGetVersion();
      List<List<String>> langs = [];
      try {
        final raw = jsonDecode(await bind.mainGetLangs()) as List;
        langs = raw.map((e) => [(e as List)[0].toString(), e[1].toString()]).toList();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _version = v;
          _langs = langs;
        });
      }
    }();
  }

  Widget _card(String title, IconData icon, List<Widget> children, {String? subtitle}) => Container(
        margin: EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
            color: SC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: SC.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Row(children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: SC.selBg, borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 18, color: SC.primary),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: SC.text)),
                  if (subtitle != null)
                    Text(subtitle, style: TextStyle(fontSize: 12, color: SC.muted)),
                ]),
              ),
            ]),
          ),
          ...children,
          SizedBox(height: 8),
        ]),
      );

  Widget _row(String label, Widget control, {String? hint}) => Container(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 14, color: SC.text)),
              if (hint != null)
                Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Text(hint, style: TextStyle(fontSize: 12, color: SC.muted)),
                ),
            ]),
          ),
          SizedBox(width: 16),
          control,
        ]),
      );

  /// Przełącznik w stylu segmentów (np. Jasny / Ciemny / Systemowy).
  Widget _seg(List<(String, String)> items, String value, Future<void> Function(String)? onChanged) {
    return Container(
      padding: EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: SC.bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: SC.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final it in items)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onChanged == null || it.$1 == value
                ? null
                : () async {
                    await onChanged(it.$1);
                    if (mounted) setState(() {});
                  },
            child: AnimatedContainer(
              duration: Duration(milliseconds: 150),
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: it.$1 == value ? SC.card : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: it.$1 == value
                    ? [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))]
                    : null,
              ),
              child: Text(it.$2,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: it.$1 == value ? FontWeight.w600 : FontWeight.w400,
                      color: onChanged == null
                          ? SC.muted
                          : (it.$1 == value ? SC.text : SC.text2))),
            ),
          ),
      ]),
    );
  }

  Widget _dropdown(List<(String, String)> items, String value, Future<void> Function(String)? onChanged) {
    final v = items.any((e) => e.$1 == value) ? value : items.first.$1;
    return Container(
      height: 36,
      padding: EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
          color: SC.bg, borderRadius: BorderRadius.circular(9), border: Border.all(color: SC.border)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: v,
          isDense: true,
          dropdownColor: SC.card,
          borderRadius: BorderRadius.circular(10),
          style: TextStyle(fontSize: 13, color: SC.text),
          icon: Icon(Icons.expand_more, size: 18, color: SC.muted),
          items: [for (final e in items) DropdownMenuItem(value: e.$1, child: Text(e.$2))],
          onChanged: onChanged == null
              ? null
              : (x) async {
                  if (x == null) return;
                  await onChanged(x);
                  if (mounted) setState(() {});
                },
        ),
      ),
    );
  }

  Widget _switch(bool on, Future<void> Function(bool)? onChanged) => Switch(
        value: on,
        activeColor: Colors.white,
        activeTrackColor: SC.primary,
        inactiveThumbColor: Colors.white,
        inactiveTrackColor: SC.border,
        onChanged: onChanged == null
            ? null
            : (v) async {
                await onChanged(v);
                if (mounted) setState(() {});
              },
      );

  /// Domyślna opcja nowych sesji (zapisywana jak w ustawieniach RustDeska).
  Widget _defaultOption(String label, String key, {String? hint}) {
    final on = getOtherDefaultSettingOption(key) == 'Y';
    return _row(
      label,
      _switch(
          on,
          isOtherDefaultSettingReadOnly(key)
              ? null
              : (v) => setOtherDefaultSettingOption(
                  key, v ? 'Y' : (key == kOptionEnableFileCopyPaste ? 'N' : defaultOptionNo))),
      hint: hint,
    );
  }

  Widget _userDefault(String key, List<(String, String)> items, {bool seg = true}) {
    final value = bind.mainGetUserDefaultOption(key: key);
    final fixed = isOptionFixed(key);
    Future<void> set(String v) => bind.mainSetUserDefaultOption(key: key, value: v);
    return seg ? _seg(items, value, fixed ? null : set) : _dropdown(items, value, fixed ? null : set);
  }

  Widget _localBool(String label, String key, {String? hint}) => _row(
        label,
        _switch(mainGetLocalBoolOptionSync(key),
            isOptionFixed(key) ? null : (v) async => await mainSetLocalBoolOption(key, v)),
        hint: hint,
      );

  List<(String, String)> _codecs() {
    final list = <(String, String)>[('auto', 'Automatycznie'), ('vp8', 'VP8'), ('vp9', 'VP9'), ('av1', 'AV1')];
    try {
      final Map hw = jsonDecode(bind.mainSupportedHwdecodings());
      if (hw['h264'] == true) list.add(('h264', 'H264 (sprzętowo)'));
      if (hw['h265'] == true) list.add(('h265', 'H265 (sprzętowo)'));
    } catch (_) {}
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final me = _c.me.value;
    final theme = MyTheme.getThemeModePreference().toShortString();
    final lang = bind.mainGetLocalOption(key: kCommConfKeyLang);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _PageHeader(title: 'Ustawienia', subtitle: 'Wygląd, domyślne ustawienia sesji i konto'),
      Expanded(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(28, 20, 28, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 760),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _card('Wygląd', Icons.palette_outlined, [
                  _row(
                      'Motyw',
                      _seg([('light', 'Jasny'), ('dark', 'Ciemny'), ('system', 'Systemowy')], theme,
                          isOptionFixed(kCommConfKeyTheme)
                              ? null
                              : (v) => MyTheme.changeDarkMode(MyTheme.themeModeFromString(v)))),
                  _row(
                    'Język sesji zdalnej',
                    _dropdown([('default', 'Systemowy'), for (final l in _langs) (l[0], l[1])],
                        lang.isEmpty ? 'default' : lang, isOptionFixed(kCommConfKeyLang) ? null : (v) async {
                      await bind.mainSetLocalOption(key: kCommConfKeyLang, value: v);
                      reloadAllWindows();
                      bind.mainChangeLanguage(lang: v);
                    }),
                    hint: 'Pasek narzędzi i okna podczas połączenia. Panel Syntly jest po polsku.',
                  ),
                ]),
                _card('Sesja zdalna', Icons.tune, subtitle: 'Domyślne dla nowych połączeń – w trakcie sesji zmienisz je z paska narzędzi', [
                  _row('Widok',
                      _userDefault(kOptionViewStyle, [(kRemoteViewStyleAdaptive, 'Dopasuj do okna'), (kRemoteViewStyleOriginal, 'Oryginalny rozmiar')])),
                  _row(
                      'Jakość obrazu',
                      _userDefault(kOptionImageQuality, [
                        (kRemoteImageQualityBest, 'Najlepsza'),
                        (kRemoteImageQualityBalanced, 'Zrównoważona'),
                        (kRemoteImageQualityLow, 'Najszybsza'),
                      ]),
                      hint: 'Przy słabym internecie wybierz „Najszybsza”.'),
                  _row('Kodek obrazu', _userDefault(kOptionCodecPreference, _codecs(), seg: false)),
                  _defaultOption('Pokazuj kursor klienta', kOptionShowRemoteCursor),
                  _defaultOption('Kopiowanie i wklejanie plików', kOptionEnableFileCopyPaste,
                      hint: 'Ctrl+C / Ctrl+V plików między Twoim komputerem a klientem.'),
                  _defaultOption('Wyłącz schowek', kOptionDisableClipboard),
                  _defaultOption('Wycisz dźwięk klienta', kOptionDisableAudio),
                  _defaultOption('Zablokuj komputer klienta po rozłączeniu', kOptionLockAfterSessionEnd,
                      hint: 'Dobre przy pracy na serwerach i komputerach bez nadzoru.'),
                  _defaultOption('Pokazuj jakość połączenia', kOptionShowQualityMonitor),
                  _defaultOption('Wierne kolory (4:4:4)', kOptionI444, hint: 'Ostrzejszy tekst, większe zużycie łącza.'),
                ]),
                _card('Okna i karty', Icons.tab_outlined, [
                  _localBool('Otwieraj połączenia w kartach', kOptionOpenNewConnInTabs,
                      hint: 'Wyłączone: każde połączenie w osobnym oknie.'),
                  _localBool('Pytaj przed zamknięciem kilku kart', kOptionEnableConfirmClosingTabs),
                  _localBool('Nie usypiaj komputera podczas połączenia', kOptionKeepAwakeDuringOutgoingSessions),
                ]),
                if (me != null)
                  _card('Konto i bezpieczeństwo', Icons.verified_user_outlined, [
                    _row('Zalogowano jako', Text('${me.displayName} (${me.username})', style: TextStyle(color: SC.text2))),
                    _row('Rola', Text(me.isSuper ? me.roleLabel : '${me.roleLabel} · ${me.tenantName}', style: TextStyle(color: SC.text2))),
                    _row(
                        'Weryfikacja dwuetapowa',
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.check_circle, size: 16, color: SC.greenText),
                          SizedBox(width: 6),
                          Text('Google Authenticator', style: TextStyle(color: SC.greenText, fontWeight: FontWeight.w600)),
                        ]),
                        hint: 'Nowy telefon lub zgubiony? Poproś administratora firmy o reset.'),
                    _row(
                        'Hasło',
                        OutlinedButton(
                            style: _outlineBtn(height: 36),
                            onPressed: () => _passwordDialog(context),
                            child: Text('Zmień hasło'))),
                    _row(
                        'Wyloguj z tego komputera',
                        OutlinedButton(
                            style: _outlineBtn(height: 36),
                            onPressed: () => gFFI.userModel.logOut(),
                            child: Text('Wyloguj', style: TextStyle(color: SC.danger)))),
                  ]),
                _card('O programie', Icons.info_outline, [
                  _row('Wersja', SelectableText(_version.isEmpty ? '—' : _version, style: TextStyle(color: SC.text2))),
                  _row('Serwer', Text('desk.syntly.pl', style: TextStyle(color: SC.text2))),
                  _row(
                    'Licencja',
                    TextButton(
                        onPressed: () => launchUrl(Uri.parse('https://github.com/Syntly/syntly-desk')),
                        child: Text('Kod źródłowy (AGPL-3.0)')),
                    hint: 'Syntly Desk powstał na bazie otwartego RustDeska.',
                  ),
                  if (isWindows)
                    _row(
                      'Instalacja',
                      _syntlyCanInstall()
                          ? ElevatedButton(
                              style: _primaryBtn(),
                              onPressed: () => _syntlyGoInstall(),
                              child: Text('Zainstaluj na tym komputerze'))
                          : Text(bind.mainIsInstalled() ? 'Zainstalowany' : 'Wersja przenośna',
                              style: TextStyle(color: SC.text2)),
                      hint: _syntlyCanInstall()
                          ? 'Skrót na pulpicie i w menu Start; bez usługi systemowej, nikt się z Tobą nie połączy.'
                          : null,
                    ),
                  _row(
                    'Pozostałe ustawienia',
                    OutlinedButton(
                        style: _outlineBtn(height: 36),
                        onPressed: () => DesktopTabPage.onAddSetting(),
                        child: Text('Zaawansowane…')),
                    hint: 'Pełne ustawienia RustDeska (skróty, nagrywanie, sieć).',
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
      _StatusBar(),
    ]);
  }
}

const _kInstallOffered = 'syntly-install-offered';

bool _syntlyCanInstall() => isWindows && !bind.isDisableInstallation() && !bind.mainIsInstalled();

Future<void> _syntlyGoInstall() async {
  await bind.mainSetLocalOption(key: _kInstallOffered, value: 'Y');
  await rustDeskWinManager.closeAllSubWindows();
  bind.mainGotoInstall();
}

Future<void> _passwordDialog(BuildContext context) async {
  final oldP = TextEditingController();
  final newP = TextEditingController();
  final newP2 = TextEditingController();
  String? err;
  var busy = false;
  await showDialog(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: StatefulBuilder(builder: (ctx, setState) {
        Future<void> save() async {
          if (newP.text.length < 8) {
            setState(() => err = 'Nowe hasło musi mieć co najmniej 8 znaków');
            return;
          }
          if (newP.text != newP2.text) {
            setState(() => err = 'Nowe hasła nie są takie same');
            return;
          }
          setState(() => busy = true);
          try {
            await SyntlyApi.changePassword(oldP.text, newP.text);
            if (ctx.mounted) Navigator.pop(ctx);
            _toast('Hasło zmienione. Zaloguj się nowym hasłem.');
            await gFFI.userModel.reset(resetOther: true);
          } on SyntlyError catch (e) {
            setState(() {
              err = e.message;
              busy = false;
            });
          } on SyntlyAuthError {
            if (ctx.mounted) Navigator.pop(ctx);
            await gFFI.userModel.reset(resetOther: true);
          }
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Zmień hasło', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Po zmianie hasła zostaniesz wylogowany na wszystkich urządzeniach.',
                  style: TextStyle(fontSize: 13, color: SC.greyText)),
              _label('Obecne hasło'),
              TextField(controller: oldP, obscureText: true, autofocus: true),
              _label('Nowe hasło (min. 8 znaków)'),
              TextField(controller: newP, obscureText: true),
              _label('Powtórz nowe hasło'),
              TextField(controller: newP2, obscureText: true, onSubmitted: (_) => save()),
              if (err != null) ...[
                SizedBox(height: 12),
                Text(err!, style: TextStyle(color: SC.danger, fontSize: 13)),
              ],
            ]),
          ),
          actions: [
            OutlinedButton(style: _outlineBtn(), onPressed: () => Navigator.pop(ctx), child: Text('Anuluj')),
            ElevatedButton(style: _primaryBtn(), onPressed: busy ? null : save, child: Text('Zmień hasło')),
          ],
        );
      }),
    ),
  );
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
      padding: EdgeInsets.fromLTRB(28, 14, 28, 14),
      decoration: BoxDecoration(
          color: SC.card, border: Border(bottom: BorderSide(color: SC.border))),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Text(subtitle!, style: TextStyle(fontSize: 13, color: SC.muted)),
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
        padding: EdgeInsets.symmetric(horizontal: 28, vertical: 11),
        decoration: BoxDecoration(
            color: SC.card, border: Border(top: BorderSide(color: SC.border))),
        child: Row(children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
                color: err.isEmpty ? SC.green : Color(0xFFD97706),
                shape: BoxShape.circle),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
                err.isEmpty
                    ? 'Gotowy do połączenia · szyfrowanie end-to-end'
                    : 'Problem z serwerem: $err',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: SC.text2)),
          ),
          Text('desk.syntly.pl', style: TextStyle(fontSize: 13, color: SC.muted)),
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
        color: on ? SC.primary : SC.card,
        borderRadius: BorderRadius.circular(5),
        border: on ? null : Border.all(color: SC.grey, width: 1.5),
      ),
      child: on ? Icon(Icons.check, size: 14, color: Colors.white) : null,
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
      padding: EdgeInsets.symmetric(horizontal: 10),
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
          border: Border.all(color: SC.card, width: 2),
        ),
      ),
    ),
  ]);
}

/// Kod z aplikacji w 6 osobnych polach (jak w Google Authenticator). Pod spodem jedno pole tekstowe,
/// więc działa wklejanie całego kodu, Backspace i autouzupełnianie kodów z systemu.
class OtpBoxes extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onCompleted;
  final bool error;
  final bool enabled;
  const OtpBoxes(
      {Key? key,
      required this.controller,
      required this.focusNode,
      required this.onCompleted,
      this.error = false,
      this.enabled = true})
      : super(key: key);

  @override
  State<OtpBoxes> createState() => _OtpBoxesState();
}

class _OtpBoxesState extends State<OtpBoxes> {
  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    widget.focusNode.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    widget.focusNode.removeListener(_refresh);
    super.dispose();
  }

  Widget _box(int i, String text) {
    final focused = widget.focusNode.hasFocus;
    final active = focused && (i == text.length || (text.length == 6 && i == 5));
    final ch = i < text.length ? text[i] : '';
    final borderColor = widget.error
        ? SC.danger
        : active
            ? SC.accent
            : ch.isNotEmpty
                ? SC.primary
                : SC.borderStrong;
    return AnimatedContainer(
      duration: Duration(milliseconds: 120),
      width: 46,
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? SC.selBg : SC.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: active || widget.error ? 2 : 1.5),
      ),
      child: ch.isNotEmpty
          ? Text(ch,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: SC.text,
                  fontFeatures: [FontFeature.tabularFigures()]))
          : active
              ? Container(width: 2, height: 26, color: SC.accent)
              : Text('·', style: TextStyle(fontSize: 22, color: SC.grey)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    return Semantics(
      label: 'Kod z aplikacji, 6 cyfr',
      textField: true,
      child: GestureDetector(
        onTap: () => widget.focusNode.requestFocus(),
        child: SizedBox(
          height: 58,
          child: Stack(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 6; i++) ...[
                if (i == 3) SizedBox(width: 16) else if (i > 0) SizedBox(width: 8),
                _box(i, text),
              ],
            ]),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: widget.controller,
                  focusNode: widget.focusNode,
                  enabled: widget.enabled,
                  autofillHints: [AutofillHints.oneTimeCode],
                  keyboardType: TextInputType.number,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6)
                  ],
                  decoration: InputDecoration(border: InputBorder.none, filled: false, counterText: ''),
                  onChanged: (v) {
                    if (v.length == 6) widget.onCompleted();
                  },
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// ID urządzenia: tylko cyfry, grupowane po 3 („123 456 789”).
class _IdFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final cut = digits.length > 12 ? digits.substring(0, 12) : digits;
    final b = StringBuffer();
    for (var i = 0; i < cut.length; i++) {
      if (i > 0 && i % 3 == 0) b.write(' ');
      b.write(cut[i]);
    }
    final t = b.toString();
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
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
        _GroupsPanel(),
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
                  trailing: _SearchField(),
                );
              }),
              _Toolbar(),
              _BulkBar(),
              Expanded(child: _DeviceArea()),
              _StatusBar(),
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
          SingleActivator(LogicalKeyboardKey.escape): () {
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
            prefixIcon: Icon(Icons.search, size: 18, color: SC.muted),
            suffixIcon: _ctl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Wyczyść',
                    icon: Icon(Icons.close, size: 16, color: SC.muted),
                    onPressed: () {
                      _ctl.clear();
                      _c.query.value = '';
                      setState(() {});
                    },
                  ),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: SC.borderStrong)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: SC.borderStrong)),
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
        padding: EdgeInsets.fromLTRB(10, 14, 10, 8),
        child: Text(t.toUpperCase(),
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: SC.muted)),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      decoration: BoxDecoration(
          color: SC.card, border: Border(right: BorderSide(color: SC.border))),
      padding: EdgeInsets.fromLTRB(12, 8, 12, 14),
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
                      padding: EdgeInsets.all(10),
                      child: Text(
                          manager
                              ? 'Nie ma jeszcze grup. Utwórz grupę dla każdej firmy klienta.'
                              : 'Nie masz dostępu do żadnej grupy. Poproś administratora firmy.',
                          style: TextStyle(fontSize: 12, color: SC.muted, height: 1.5)),
                    ),
                  if (manager) ...[
                    SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SC.primary,
                        minimumSize: Size(0, 42),
                        side: BorderSide(color: SC.dashed),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        textStyle:
                            TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      icon: Icon(Icons.add, size: 18),
                      label: Text('Nowa grupa'),
                      onPressed: () => showGroupDialog(context),
                    ),
                  ],
                ],
              ),
            ),
            if (manager)
              Padding(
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
              ? SC.dropHover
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
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Row(children: [
                if (color != null) ...[_dot(color!), SizedBox(width: 10)],
                Expanded(
                  child: Text(name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          color: on ? SC.selText : SC.text,
                          fontWeight: on ? FontWeight.w600 : FontWeight.w500)),
                ),
                Text('$count',
                    style: TextStyle(fontSize: 13, color: SC.muted)),
                if (group != null)
                  SizedBox(
                    width: 26,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      splashRadius: 14,
                      tooltip: 'Opcje grupy',
                      icon: Icon(Icons.more_vert, size: 16, color: SC.muted),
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
    items: [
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
        title: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: SizedBox(
            width: 400,
            child: Text(text, style: TextStyle(color: SC.greyText, height: 1.5))),
        actions: [
          OutlinedButton(
              style: _outlineBtn(),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Anuluj')),
          ElevatedButton(
              style: danger
                  ? _primaryBtn().copyWith(
                      backgroundColor: WidgetStatePropertyAll(SC.danger))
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
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    'Jedna grupa = jedna firma klienta. Urządzenia z grupy widzą tylko technicy, którym dasz do niej dostęp.',
                    style: TextStyle(fontSize: 14, color: SC.greyText, height: 1.5)),
                SizedBox(height: 18),
                Text('Nazwa grupy',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                SizedBox(height: 6),
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: InputDecoration(hintText: 'np. Przychodnia Zdrowie'),
                  onSubmitted: (_) => save(),
                ),
                SizedBox(height: 16),
                Text('Kolor',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in kSyntlyGroupColors)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => color = c),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: hexColor(c),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: color == c ? SC.text : SC.card, width: 3),
                            boxShadow: [
                              BoxShadow(color: SC.borderStrong, spreadRadius: 1)
                            ],
                          ),
                        ),
                      ),
                    ),
                ]),
                if (group == null && withRowIds != null && withRowIds.isNotEmpty) ...[
                  SizedBox(height: 16),
                  Row(children: [
                    _checkbox(addPicked, () => setState(() => addPicked = !addPicked)),
                    SizedBox(width: 10),
                    Text('Dodaj zaznaczone (${withRowIds.length}) do nowej grupy',
                        style: TextStyle(color: SC.text2)),
                  ]),
                ],
                if (err != null) ...[
                  SizedBox(height: 12),
                  Text(err!, style: TextStyle(color: SC.danger, fontSize: 13)),
                ],
              ],
            ),
          ),
          actions: [
            OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => Navigator.pop(ctx),
                child: Text('Anuluj')),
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
      padding: EdgeInsets.fromLTRB(28, 16, 28, 12),
      child: Obx(() {
        final st = _c.status.value;
        Widget filter(String k, String label) => Padding(
              padding: EdgeInsets.only(right: 6),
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
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  Icon(icon, size: 16, color: on ? Colors.white : SC.text2),
                  SizedBox(width: 6),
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
          Spacer(),
          Container(
            padding: EdgeInsets.all(3),
            decoration: BoxDecoration(
                color: SC.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: SC.borderStrong)),
            child: Row(children: [
              viewBtn(false, Icons.format_list_bulleted, 'Lista'),
              viewBtn(true, Icons.grid_view, 'Kafelki'),
            ]),
          ),
          SizedBox(width: 10),
          _ColumnsButton(),
          SizedBox(width: 6),
          IconButton(
            tooltip: 'Odśwież',
            icon: Icon(Icons.refresh, color: SC.text2),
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
      offset: Offset(0, 46),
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
        PopupMenuItem<String>(
            enabled: false,
            child: Text('Pokazuj kolumny',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: SC.primary))),
        for (final e in kColDefs.entries)
          PopupMenuItem<String>(
            value: e.key,
            child: Row(children: [
              _checkbox(_c.cols[e.key] ?? false, () {}),
              SizedBox(width: 12),
              Text(e.value),
            ]),
          ),
        PopupMenuDivider(),
        PopupMenuItem<String>(value: '_reset', child: Text('Przywróć domyślne')),
      ],
      child: Container(
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
            color: SC.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: SC.borderStrong)),
        child: Row(children: [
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
      if (n == 0 || !_c.isManager) return SizedBox.shrink();
      return Container(
        margin: EdgeInsets.fromLTRB(28, 0, 28, 12),
        padding: EdgeInsets.fromLTRB(18, 8, 8, 8),
        decoration:
            BoxDecoration(color: SC.navy, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Text('Zaznaczono $n ${plDevices(n)}',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          Spacer(),
          PopupMenuButton<int>(
            tooltip: 'Przenieś do grupy',
            offset: Offset(0, 44),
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
              padding: EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                  color: SC.primary, borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                Text('Przenieś do grupy',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                SizedBox(width: 6),
                Icon(Icons.expand_more, color: Colors.white, size: 18),
              ]),
            ),
          ),
          SizedBox(width: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: Size(0, 38),
              side: BorderSide(color: Color(0x4DFFFFFF)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => _c.picked.clear(),
            child: Text('Odznacz'),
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
          SizedBox(width: 10),
          Text('Nieprzypisane')
        ])));
  }
  for (final g in _c.groups) {
    if (g.id == currentGroupId) continue;
    items.add(PopupMenuItem<int>(
        value: g.id,
        child: Row(children: [
          _dot(g.colorValue),
          SizedBox(width: 10),
          Flexible(child: Text(g.name, overflow: TextOverflow.ellipsis))
        ])));
  }
  if (withNew) {
    items.add(PopupMenuDivider());
    items.add(PopupMenuItem<int>(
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
        return Center(child: CircularProgressIndicator(color: SC.primary));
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
      if (list.isEmpty) return _EmptyState();
      return Padding(
        padding: EdgeInsets.fromLTRB(28, 0, 28, 16),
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
    } else if (_c.devices.isEmpty && (_c.me.value?.isSuper ?? false)) {
      text = 'Widzisz tylko urządzenia bez firmy i urządzenia firm, które udzieliły Syntly dostępu serwisowego. Teraz nie ma żadnych.';
    } else if (_c.devices.isEmpty) {
      text = _c.isManager
          ? 'Komputer klienta pojawi się tu, gdy w Syntly Desk u klienta zostanie wpisany kod Twojej firmy (Zarządzanie → Firma i dostęp) albo po pierwszym połączeniu z nim przez „Pomoc zdalna”.'
          : 'Nie masz jeszcze dostępu do żadnych urządzeń. Poproś administratora firmy o dostęp do grupy.';
    } else if (_c.sel.value == 'recent') {
      text = 'Brak ostatnich połączeń.';
    } else {
      text = _c.isManager
          ? 'Ta grupa jest pusta. Przeciągnij do niej urządzenia z „Nieprzypisane” albo zaznacz je i wybierz „Przenieś do grupy”.'
          : 'Brak urządzeń w tym widoku.';
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(28, 0, 28, 16),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 60),
          decoration: BoxDecoration(
              color: SC.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: SC.borderStrong)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Brak urządzeń',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            SizedBox(height: 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 420),
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: SC.greyText, height: 1.5)),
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
  final w = Padding(padding: EdgeInsets.only(right: 12), child: child);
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
          color: SC.card,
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
          SizedBox(width: 140),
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
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: SC.navy,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 12)]),
        child: Text(
            ids.length == 1 ? d.name : '${ids.length} ${plDevices(ids.length)}',
            style: TextStyle(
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
          SizedBox(width: 8),
          Flexible(
              child: Text(_c.groupName(d),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: SC.text2))),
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
        return Text(v, overflow: TextOverflow.ellipsis, style: TextStyle(color: SC.text2));
    }
  }

  @override
  Widget build(BuildContext context) {
    final picked = _c.picked.contains(d.rowId);
    final manager = _c.isManager;
    return _draggable(
      d,
      Material(
        color: picked ? SC.pickedBg : SC.card,
        child: InkWell(
          hoverColor: SC.rowHover,
          onDoubleTap: () => _connect(context, d),
          onTap: manager
              ? () => picked ? _c.picked.remove(d.rowId) : _c.picked.add(d.rowId)
              : null,
          onSecondaryTapDown: (e) => _deviceMenu(context, d, e.globalPosition),
          child: Container(
            height: 62,
            decoration: BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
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
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(d.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        Text('ID ${formatDeviceId(d.id)}',
                            style: TextStyle(fontSize: 12, color: SC.muted)),
                      ],
                    ),
                  ),
                  SizedBox(width: 12),
                ]),
              ),
              for (final c in cols) _cell(c, _value(c.key)),
              SizedBox(
                width: 140,
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  ElevatedButton(
                    style: d.online ? _primaryBtn(height: 36) : _quietBtn(height: 36),
                    onPressed: () => _connect(context, d),
                    child: Text('Połącz'),
                  ),
                  Builder(
                    builder: (bctx) => IconButton(
                      tooltip: 'Więcej akcji',
                      splashRadius: 18,
                      icon: Icon(Icons.more_vert, size: 18, color: SC.muted),
                      onPressed: () {
                        final box = bctx.findRenderObject() as RenderBox;
                        _deviceMenu(bctx, d,
                            box.localToGlobal(Offset(box.size.width, box.size.height)));
                      },
                    ),
                  ),
                  SizedBox(width: 6),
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
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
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
              padding: EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: SC.card,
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
                  Spacer(),
                  _statusPill(d.online),
                ]),
                SizedBox(height: 8),
                _deviceIcon(d, size: 52),
                SizedBox(height: 10),
                Text(d.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                SizedBox(height: 4),
                Text('ID ${formatDeviceId(d.id)} · ${d.os}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: SC.muted)),
                SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _dot(_c.groupColor(d)),
                  SizedBox(width: 6),
                  Flexible(
                      child: Text(_c.groupName(d),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: SC.text2))),
                ]),
                SizedBox(height: 4),
                Text('Ostatnio online: ${seenLabel(d, _c.now.value)}',
                    style: TextStyle(fontSize: 12, color: SC.muted)),
                Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: d.online ? _primaryBtn(height: 40) : _quietBtn(height: 40),
                    onPressed: () => _connect(context, d),
                    child: Text('Połącz'),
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
      PopupMenuItem(value: 'connect', child: Text('Połącz')),
      PopupMenuItem(value: 'files', child: Text('Przesyłanie plików')),
      PopupMenuItem(value: 'details', child: Text('Szczegóły urządzenia')),
      PopupMenuItem(value: 'copy', child: Text('Kopiuj ID')),
      if (_c.me.value?.isSuper ?? false)
        PopupMenuItem(value: 'tenant', child: Text('Przypisz do firmy…')),
      if (manager) ...[
        PopupMenuDivider(),
        PopupMenuItem(value: 'rename', child: Text('Zmień nazwę')),
        PopupMenuItem(value: 'move', child: Text('Przenieś do grupy…')),
        PopupMenuDivider(),
        PopupMenuItem(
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
    case 'details':
      await _deviceDetailsDialog(context, d);
      break;
    case 'tenant':
      await _assignTenantDialog(context, d);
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

Future<void> _deviceDetailsDialog(BuildContext context, SDevice d) async {
  Map<String, dynamic>? info;
  String? err;
  try {
    info = await SyntlyApi.deviceDetail(d.rowId);
  } on SyntlyError catch (e) {
    err = e.message;
  } catch (_) {
    err = 'Nie udało się pobrać szczegółów';
  }
  if (!context.mounted) return;
  final rows = <(String, String)>[
    ('ID', formatDeviceId(d.id)),
    ('Status', d.online ? 'Online' : 'Offline · ${seenLabel(d, _c.now.value)}'),
    ('Grupa', _c.groupName(d)),
    ('Komputer', d.hostname),
    ('Użytkownik Windows/macOS', d.username),
    ('System', d.os),
    ('Procesor', (info?['cpu'] ?? '').toString()),
    ('Pamięć', (info?['memory'] ?? '').toString()),
    ('Wersja Syntly Desk', d.version),
    if (d.ip.isNotEmpty) ('Ostatni adres IP', d.ip),
    ('Połączenia', (info?['connections'] ?? '—').toString()),
    ('Dodane', (info?['created_at'] ?? '').toString()),
  ];
  await showDialog(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: EdgeInsets.fromLTRB(24, 22, 24, 0),
        title: Row(children: [
          _deviceIcon(d, size: 44),
          SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              Text('ID ${formatDeviceId(d.id)}', style: TextStyle(fontSize: 13, color: SC.muted)),
            ]),
          ),
        ]),
        content: SizedBox(
          width: 480,
          child: err != null
              ? Text(err, style: TextStyle(color: SC.danger))
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final r in rows)
                    if (r.$2.trim().isNotEmpty)
                      Container(
                        padding: EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: SC.rowLine))),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(
                              width: 190,
                              child: Text(r.$1, style: TextStyle(fontSize: 13, color: SC.muted))),
                          Expanded(child: SelectableText(r.$2, style: TextStyle(fontSize: 14, color: SC.text))),
                        ]),
                      ),
                ]),
        ),
        actions: [
          OutlinedButton(style: _outlineBtn(), onPressed: () => Navigator.pop(ctx), child: Text('Zamknij')),
          OutlinedButton(
              style: _outlineBtn(),
              onPressed: () {
                Navigator.pop(ctx);
                _connect(context, d, files: true);
              },
              child: Text('Pliki')),
          ElevatedButton(
              style: _primaryBtn(),
              onPressed: () {
                Navigator.pop(ctx);
                _connect(context, d);
              },
              child: Text('Połącz')),
        ],
      ),
    ),
  );
}

Future<void> _renameDialog(BuildContext context, SDevice d) async {
  final ctl = TextEditingController(text: d.alias.isNotEmpty ? d.alias : d.name);
  await showDialog(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Zmień nazwę urządzenia',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ID ${formatDeviceId(d.id)} · nazwa komputera: ${d.hostname}',
                style: TextStyle(fontSize: 13, color: SC.muted)),
            SizedBox(height: 12),
            TextField(controller: ctl, autofocus: true),
            SizedBox(height: 6),
            Text('Zostaw puste, aby używać nazwy komputera.',
                style: TextStyle(fontSize: 12, color: SC.muted)),
          ]),
        ),
        actions: [
          OutlinedButton(
              style: _outlineBtn(),
              onPressed: () => Navigator.pop(ctx),
              child: Text('Anuluj')),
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
            child: Text('Zapisz'),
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

  String get _digits => _id.text.replaceAll(' ', '');

  void _go({bool files = false}) {
    if (_digits.length < 6) return;
    connect(context, _digits, isFileTransfer: files);
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    final v = _IdFormatter().formatEditUpdate(
        TextEditingValue.empty, TextEditingValue(text: d?.text ?? ''));
    setState(() => _id.value = v);
  }

  Widget _recent() {
    return Obx(() {
      final items = <Widget>[];
      for (final id in _c.recentIds.take(6)) {
        final d = _c.devices.firstWhereOrNull((x) => x.id == id);
        items.add(Container(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
          child: Row(children: [
            if (d != null) _deviceIcon(d, size: 34) else Icon(Icons.desktop_windows_outlined, color: SC.muted),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d?.name ?? 'Urządzenie', overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600)),
                Text('ID ${formatDeviceId(id)}${d != null ? ' · ${_c.groupName(d)}' : ''}',
                    overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: SC.muted)),
              ]),
            ),
            if (d != null) ...[_statusPill(d.online), SizedBox(width: 10)],
            ElevatedButton(
              style: (d?.online ?? false) ? _primaryBtn(height: 34) : _quietBtn(height: 34),
              onPressed: () => connect(context, id),
              child: Text('Połącz'),
            ),
          ]),
        ));
      }
      if (items.isEmpty) return SizedBox.shrink();
      return Container(
        width: 560,
        margin: EdgeInsets.only(top: 18),
        decoration: BoxDecoration(
            color: SC.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: SC.border)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Text('OSTATNIE POŁĄCZENIA',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: SC.muted)),
          ),
          ...items,
        ]),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = _digits.length >= 6;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _PageHeader(
          title: 'Pomoc zdalna',
          subtitle: 'Połącz się z komputerem klienta po ID i haśle z programu Syntly Desk'),
      Expanded(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Column(children: [
            Container(
              width: 560,
              padding: EdgeInsets.all(28),
              decoration: BoxDecoration(
                  color: SC.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SC.border)),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: SC.selBg, borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.swap_horiz, color: SC.primary),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Połącz z klientem', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('Poproś klienta o ID i hasło z okna Syntly Desk.',
                          style: TextStyle(fontSize: 13, color: SC.greyText)),
                    ]),
                  ),
                ]),
                SizedBox(height: 22),
                Text('ID klienta', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                SizedBox(height: 8),
                TextField(
                  controller: _id,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [_IdFormatter()],
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _go(),
                  style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4,
                      color: SC.text,
                      fontFeatures: [FontFeature.tabularFigures()]),
                  decoration: InputDecoration(
                    hintText: '123 456 789',
                    hintStyle: TextStyle(fontSize: 32, fontWeight: FontWeight.w600, letterSpacing: 4, color: SC.borderStrong),
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(left: 12),
                      child: Icon(Icons.desktop_windows_outlined, color: SC.muted),
                    ),
                    suffixIcon: Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: _id.text.isEmpty
                          ? IconButton(
                              tooltip: 'Wklej ID',
                              icon: Icon(Icons.content_paste, size: 20, color: SC.muted),
                              onPressed: _paste)
                          : IconButton(
                              tooltip: 'Wyczyść',
                              icon: Icon(Icons.close, size: 20, color: SC.muted),
                              onPressed: () => setState(() => _id.clear())),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: SC.borderStrong)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: SC.borderStrong)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: SC.accent, width: 2)),
                  ),
                ),
                SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: ElevatedButton.icon(
                        style: _primaryBtn(height: 48),
                        onPressed: ready ? () => _go() : null,
                        icon: Icon(Icons.play_arrow_rounded, size: 20),
                        label: Text('Połącz', style: TextStyle(fontSize: 15))),
                  ),
                  SizedBox(width: 10),
                  OutlinedButton.icon(
                      style: _outlineBtn(height: 48),
                      onPressed: ready ? () => _go(files: true) : null,
                      icon: Icon(Icons.folder_open_outlined, size: 18),
                      label: Text('Pliki')),
                ]),
                SizedBox(height: 16),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.info_outline, size: 16, color: SC.muted),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        'Po pierwszym połączeniu urządzenie pojawi się w Twojej liście w „Nieprzypisane”.',
                        style: TextStyle(fontSize: 13, color: SC.greyText, height: 1.5)),
                  ),
                ]),
              ]),
            ),
            _recent(),
          ]),
        ),
      ),
      _StatusBar(),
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

class _HCol {
  final String label;
  final int flex;
  final Widget Function(Map<String, dynamic>) cell;
  const _HCol(this.label, this.flex, this.cell);
}

Widget _hText(String v, {bool bold = false, Color? color}) => Text(v.isEmpty ? '—' : v,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(color: color ?? (bold ? SC.text : SC.text2), fontWeight: bold ? FontWeight.w600 : FontWeight.w400));

Widget _hDevice(Map<String, dynamic> r) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _hText((r['peer_name'] ?? '').toString(), bold: true),
      Text('ID ${formatDeviceId((r['peer_id'] ?? '').toString())}', style: TextStyle(fontSize: 12, color: SC.muted)),
    ]);

String _hTech(Map<String, dynamic> r) {
  final t = (r['technician'] ?? '').toString();
  return t.isNotEmpty ? t : (r['from_name'] ?? '').toString();
}

String _duration(Map<String, dynamic> r) {
  final close = (r['close_time'] ?? 0) as int;
  if (close <= 0) return '—';
  final start = DateTime.tryParse((r['created_at'] ?? '').toString().replaceFirst(' ', 'T'));
  if (start == null) return '—';
  final secs = close - start.millisecondsSinceEpoch ~/ 1000;
  if (secs < 0) return '—';
  if (secs < 60) return '$secs s';
  final m = secs ~/ 60;
  if (m < 60) return '$m min';
  return '${m ~/ 60} godz. ${m % 60} min';
}

class _HistoryPageState extends State<_HistoryPage> {
  String _tab = 'conn';

  List<_HCol> get _cols {
    switch (_tab) {
      case 'files':
        return [
          _HCol('DATA', 10, (r) => _hText((r['created_at'] ?? '').toString())),
          _HCol('URZĄDZENIE', 13, _hDevice),
          _HCol('TECHNIK', 10, (r) => _hText(_hTech(r))),
          _HCol('PLIK LUB FOLDER', 20, (r) => Row(children: [
                Icon((r['is_file'] ?? true) == true ? Icons.insert_drive_file_outlined : Icons.folder_outlined,
                    size: 16, color: SC.muted),
                SizedBox(width: 6),
                Expanded(
                    child: Tooltip(
                        message: (r['path'] ?? '').toString(),
                        child: _hText((r['path'] ?? '').toString()))),
              ])),
          _HCol('KIERUNEK', 11, (r) => _hText(
              (r['type'] ?? 0) == 1 ? 'Wysłano do klienta' : 'Pobrano od klienta')),
        ];
      case 'logins':
        return [
          _HCol('DATA', 10, (r) => _hText((r['created_at'] ?? '').toString())),
          _HCol('OSOBA', 12, (r) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _hText(((r['name'] ?? '') as String).isNotEmpty ? r['name'] : (r['username'] ?? '').toString(), bold: true),
                Text((r['username'] ?? '').toString(), style: TextStyle(fontSize: 12, color: SC.muted)),
              ])),
          _HCol('GDZIE', 9, (r) => _hText(switch ((r['client'] ?? '').toString()) {
                'webadmin' => 'Panel www',
                'webclient' => 'Przeglądarka',
                _ => 'Syntly Desk Admin',
              })),
          _HCol('SYSTEM', 8, (r) => _hText((r['platform'] ?? '').toString())),
          _HCol('ADRES IP', 9, (r) => _hText((r['ip'] ?? '').toString())),
        ];
      default:
        return [
          _HCol('DATA', 10, (r) => _hText((r['created_at'] ?? '').toString())),
          _HCol('URZĄDZENIE', 16, _hDevice),
          _HCol('TECHNIK', 12, (r) => _hText(_hTech(r))),
          _HCol('CZAS', 8, (r) => _hText(_duration(r))),
          _HCol('RODZAJ', 8, (r) => _hText(switch ((r['type'] ?? 0) as int) {
                1 => 'Pliki',
                2 => 'Kamera',
                3 => 'Terminal',
                4 => 'Tunel',
                _ => 'Pulpit zdalny',
              })),
        ];
    }
  }

  String get _path => switch (_tab) {
        'files' => '/history/files',
        'logins' => '/history/logins',
        _ => '/history',
      };

  @override
  Widget build(BuildContext context) {
    Widget tabBtn(String k, String label) => Padding(
          padding: EdgeInsets.only(right: 6),
          child: OutlinedButton(
              style: _outlineBtn(on: _tab == k), onPressed: () => setState(() => _tab = k), child: Text(label)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _PageHeader(
        title: 'Historia',
        subtitle: _c.isManager ? 'Wszystkie działania w Twojej firmie' : 'Twoje urządzenia i logowania',
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(28, 16, 28, 0),
        child: Row(children: [
          tabBtn('conn', 'Połączenia'),
          tabBtn('files', 'Przesyłanie plików'),
          tabBtn('logins', 'Logowania'),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: EdgeInsets.fromLTRB(28, 16, 28, 16),
          child: _PagedTable(key: ValueKey(_tab), path: _path, cols: _cols),
        ),
      ),
      _StatusBar(),
    ]);
  }
}

class _PagedTable extends StatefulWidget {
  final String path;
  final List<_HCol> cols;
  const _PagedTable({Key? key, required this.path, required this.cols}) : super(key: key);

  @override
  State<_PagedTable> createState() => _PagedTableState();
}

class _PagedTableState extends State<_PagedTable> {
  final _rows = <Map<String, dynamic>>[];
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
      final (list, total) = await SyntlyApi.page(widget.path, _page + 1);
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

  @override
  Widget build(BuildContext context) {
    final hs = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: SC.muted);
    return Container(
      decoration: BoxDecoration(
          color: SC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: SC.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            for (final c in widget.cols) Expanded(flex: c.flex, child: Text(c.label, style: hs)),
            IconButton(
              tooltip: 'Odśwież',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.refresh, size: 18, color: SC.muted),
              onPressed: () {
                _rows.clear();
                _page = 0;
                _more();
              },
            ),
          ]),
        ),
        Expanded(
          child: _err != null && _rows.isEmpty
              ? Center(child: Text(_err!, style: TextStyle(color: SC.danger)))
              : _rows.isEmpty
                  ? Center(
                      child: _busy
                          ? CircularProgressIndicator(color: SC.primary)
                          : Text('Brak wpisów', style: TextStyle(color: SC.muted)))
                  : ListView.builder(
                      itemCount: _rows.length + (_rows.length < _total ? 1 : 0),
                      itemBuilder: (ctx, i) {
                        if (i >= _rows.length) {
                          return Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(
                              child: OutlinedButton(
                                  style: _outlineBtn(), onPressed: _busy ? null : _more, child: Text('Pokaż starsze')),
                            ),
                          );
                        }
                        final r = _rows[i];
                        return Container(
                          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          decoration: BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
                          child: Row(children: [
                            for (final c in widget.cols)
                              Expanded(
                                  flex: c.flex,
                                  child: Padding(padding: EdgeInsets.only(right: 12), child: c.cell(r))),
                            SizedBox(width: 40),
                          ]),
                        );
                      },
                    ),
        ),
      ]),
    );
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
          padding: EdgeInsets.only(right: 6),
          child: OutlinedButton(
              style: _outlineBtn(on: _tab == k),
              onPressed: () => setState(() => _tab = k),
              child: Text(label)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _PageHeader(
        title: 'Zarządzanie',
        subtitle: me.isSuper ? 'Syntly · wszystkie firmy' : me.tenantName,
        trailing: _tab == 'company' ? null : ElevatedButton.icon(
          style: _primaryBtn(),
          icon: Icon(Icons.add, size: 18),
          label: Text(_tab == 'tenants' ? 'Dodaj firmę' : (me.isSuper ? 'Dodaj konto Syntly' : 'Dodaj technika')),
          onPressed: () async {
            final ok = _tab == 'tenants'
                ? await _tenantDialog(context)
                : await _userDialog(context, null);
            if (ok == true) _load();
          },
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(28, 16, 28, 0),
        child: Row(children: [
          tabBtn('users', me.isSuper ? 'Konta Syntly' : 'Konta'),
          if (me.isSuper) tabBtn('tenants', 'Firmy') else tabBtn('company', 'Firma i dostęp'),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: EdgeInsets.fromLTRB(28, 16, 28, 16),
          child: _tab == 'company'
              ? _CompanyTab()
              : _busy
              ? Center(child: CircularProgressIndicator(color: SC.primary))
              : _err != null
                  ? Center(child: Text(_err!, style: TextStyle(color: SC.danger)))
                  : _tab == 'tenants'
                      ? _tenantsTable()
                      : _usersTable(me),
        ),
      ),
      _StatusBar(),
    ]);
  }

  Widget _tableBox(List<Widget> header, List<Widget> rows) {
    return Container(
      decoration: BoxDecoration(
          color: SC.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SC.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(children: header)),
        Expanded(child: ListView(children: rows)),
      ]),
    );
  }

  static TextStyle get _hs => TextStyle(
      fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: SC.muted);

  Widget _usersTable(SMe me) {
    final groups = {for (final g in _c.groups) g.id: g};
    return _tableBox([
      Expanded(flex: 14, child: Text('OSOBA', style: _hs)),
      Expanded(flex: 9, child: Text('ROLA', style: _hs)),
      Expanded(flex: 16, child: Text('DOSTĘP DO GRUP', style: _hs)),
      Expanded(flex: 7, child: Text('STATUS', style: _hs)),
      Expanded(flex: 8, child: Text('MFA', style: _hs)),
      SizedBox(width: 90),
    ], [
      for (final u in _users)
        Container(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration:
              BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
          child: Row(children: [
            Expanded(
              flex: 14,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.displayName + (u.id == me.id ? ' (Ty)' : ''),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w600)),
                Text(u.email.isNotEmpty ? '${u.username} · ${u.email}' : u.username,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: SC.muted)),
              ]),
            ),
            Expanded(
                flex: 9,
                child: Text(
                    u.isAdmin
                        ? (u.tenantId == 0 ? 'Superadministrator' : 'Administrator')
                        : 'Technik',
                    style: TextStyle(color: SC.text2))),
            Expanded(
              flex: 16,
              child: u.isAdmin
                  ? Text('Wszystkie urządzenia firmy',
                      style: TextStyle(color: SC.text2))
                  : u.groupIds.isEmpty
                      ? Text('Brak dostępu', style: TextStyle(color: SC.danger))
                      : Wrap(spacing: 6, runSpacing: 4, children: [
                          for (final gid in u.groupIds)
                            if (groups[gid] != null)
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                _dot(groups[gid]!.colorValue, size: 8),
                                SizedBox(width: 4),
                                Text(groups[gid]!.name,
                                    style: TextStyle(fontSize: 13, color: SC.text2)),
                              ]),
                        ]),
            ),
            Expanded(
              flex: 7,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: u.enabled ? SC.greenBg : SC.errBg,
                      borderRadius: BorderRadius.circular(999)),
                  child: Text(u.enabled ? 'Aktywny' : 'Zablokowany',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: u.enabled ? SC.greenText : SC.danger)),
                ),
              ),
            ),
            Expanded(
              flex: 8,
              child: Row(children: [
                Icon(u.mfa ? Icons.verified_user_outlined : Icons.schedule,
                    size: 16, color: u.mfa ? SC.greenText : SC.muted),
                SizedBox(width: 6),
                Flexible(
                  child: Text(u.mfa ? 'Włączone' : 'Przy 1. logowaniu',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: u.mfa ? SC.text2 : SC.muted)),
                ),
              ]),
            ),
            SizedBox(
              width: 90,
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                IconButton(
                  tooltip: 'Edytuj',
                  icon: Icon(Icons.edit_outlined, size: 18, color: SC.text2),
                  onPressed: () async {
                    if (await _userDialog(context, u) == true) _load();
                  },
                ),
                if (u.id != me.id)
                  IconButton(
                    tooltip: 'Usuń konto',
                    icon: Icon(Icons.delete_outline, size: 18, color: SC.danger),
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
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        margin: EdgeInsets.only(bottom: 12),
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(color: SC.selBg, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.privacy_tip_outlined, color: SC.primary),
          SizedBox(width: 10),
          Expanded(
            child: Text(
                'Nie widzimy urządzeń, kont ani historii firm. Dane firmy są widoczne tylko wtedy, gdy jej administrator '
                'udzieli dostępu serwisowego (Zarządzanie → Firma i dostęp). Każde nasze wejście zapisuje się w jej logu.',
                style: TextStyle(fontSize: 13, color: SC.selText, height: 1.4)),
          ),
        ]),
      ),
      Expanded(
        child: _tableBox([
          Expanded(flex: 14, child: Text('FIRMA', style: _hs)),
          Expanded(flex: 7, child: Text('KOD', style: _hs)),
          Expanded(flex: 6, child: Text('KONTA', style: _hs)),
          Expanded(flex: 7, child: Text('URZĄDZENIA', style: _hs)),
          Expanded(flex: 10, child: Text('DOSTĘP SERWISOWY', style: _hs)),
          Expanded(flex: 7, child: Text('STATUS', style: _hs)),
          SizedBox(width: 210),
        ], [
          for (final t in _tenants)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
              child: Row(children: [
                Expanded(flex: 14, child: Text(t.name, style: TextStyle(fontWeight: FontWeight.w600))),
                Expanded(
                    flex: 7,
                    child: SelectableText(t.enrollCode,
                        style: TextStyle(color: SC.text2, fontWeight: FontWeight.w600, letterSpacing: 1))),
                Expanded(flex: 6, child: Text('${t.users}', style: TextStyle(color: SC.text2))),
                Expanded(flex: 7, child: Text('${t.devices}', style: TextStyle(color: SC.text2))),
                Expanded(
                    flex: 10,
                    child: Text(t.supportActive ? 'Do ${_untilLabel(t.supportUntil)}' : 'Brak',
                        style: TextStyle(color: t.supportActive ? SC.greenText : SC.muted))),
                Expanded(
                    flex: 7,
                    child: Text(t.status == 1 ? 'Aktywna' : 'Zablokowana',
                        style: TextStyle(color: t.status == 1 ? SC.greenText : SC.danger))),
                SizedBox(
                  width: 210,
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    OutlinedButton(
                      style: _outlineBtn(height: 34),
                      onPressed: () async {
                        await _tenantAdminsDialog(context, t);
                        _load();
                      },
                      child: Text('Administratorzy'),
                    ),
                    SizedBox(width: 6),
                    OutlinedButton(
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
                  ]),
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }
}

Future<void> _tenantAdminsDialog(BuildContext context, STenant t) async {
  await showDialog(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: StatefulBuilder(builder: (ctx, setState) {
        Future<void> act(Map<String, dynamic> a, Map<String, dynamic> body, String title, String text) async {
          final ok = await _confirm(ctx, title, text, action: 'Tak');
          if (ok != true) return;
          try {
            await SyntlyApi.adminSupport(t.id, a['id'] as int, body);
            if (body['password'] != null) {
              await Clipboard.setData(ClipboardData(text: body['password'] as String));
              _toast('Nowe hasło skopiowane do schowka – przekaż je bezpiecznie');
            } else {
              _toast('Zrobione');
            }
          } on SyntlyError catch (e) {
            _toast(e.message, error: true);
          }
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Administratorzy: ${t.name}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 560,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                  'Pomoc, gdy administrator firmy stracił dostęp. Firma zobaczy każdą taką zmianę w logu dostępu Syntly.',
                  style: TextStyle(fontSize: 13, color: SC.greyText)),
              SizedBox(height: 12),
              if (t.admins.isEmpty) Text('Brak administratorów', style: TextStyle(color: SC.muted)),
              for (final a in t.admins)
                Container(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: SC.rowLine))),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(((a['nickname'] ?? '') as String).isNotEmpty ? a['nickname'] : a['username'].toString(),
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        Text('${a['username']} · MFA ${a['mfa'] == true ? 'włączone' : 'nieskonfigurowane'}'
                            '${a['status'] == 1 ? '' : ' · zablokowany'}',
                            style: TextStyle(fontSize: 12, color: SC.muted)),
                      ]),
                    ),
                    TextButton(
                        onPressed: () => act(a, {'password': _randomPassword()}, 'Ustawić nowe hasło?',
                            'Wygeneruję nowe hasło i skopiuję je do schowka. Stare przestanie działać.'),
                        child: Text('Nowe hasło')),
                    TextButton(
                        onPressed: () => act(a, {'reset_mfa': true}, 'Zresetować MFA?',
                            'Przy następnym logowaniu administrator zeskanuje nowy kod QR.'),
                        child: Text('Reset MFA')),
                    if (a['status'] != 1)
                      TextButton(
                          onPressed: () => act(a, {'status': 1}, 'Odblokować konto?', 'Konto znów będzie mogło się logować.'),
                          child: Text('Odblokuj')),
                  ]),
                ),
            ]),
          ),
          actions: [
            OutlinedButton(style: _outlineBtn(), onPressed: () => Navigator.pop(ctx), child: Text('Zamknij')),
          ],
        );
      }),
    ),
  );
}

Future<void> _assignTenantDialog(BuildContext context, SDevice d) async {
  List<STenant> tenants;
  try {
    tenants = await SyntlyApi.tenants();
  } on SyntlyError catch (e) {
    _toast(e.message, error: true);
    return;
  }
  if (!context.mounted) return;
  final active = tenants.where((t) => t.status == 1).toList();
  final picked = await showDialog<STenant>(
    context: context,
    builder: (ctx) => Theme(
      data: _syntlyTheme(context),
      child: SimpleDialog(
        title: Text('Przypisz ${d.name} do firmy'),
        children: [
          if (active.isEmpty)
            Padding(padding: EdgeInsets.all(16), child: Text('Brak aktywnych firm', style: TextStyle(color: SC.muted))),
          for (final t in active)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, t), child: Text(t.name)),
        ],
      ),
    ),
  );
  if (picked == null) return;
  try {
    await SyntlyApi.assignTenant(d.rowId, picked.id);
    await _c.refreshDevices();
    _toast('Przypisano do firmy ${picked.name}');
  } on SyntlyError catch (e) {
    _toast(e.message, error: true);
  }
}

class _CompanyTab extends StatefulWidget {
  const _CompanyTab();

  @override
  State<_CompanyTab> createState() => _CompanyTabState();
}

class _CompanyTabState extends State<_CompanyTab> {
  Map<String, dynamic>? _co;
  String? _err;
  int _logKey = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await SyntlyApi.company();
      setState(() {
        _co = c;
        _err = null;
      });
    } on SyntlyError catch (e) {
      setState(() => _err = e.message);
    } on SyntlyAuthError {
      await gFFI.userModel.reset(resetOther: true);
    }
  }

  Future<void> _support(int hours) async {
    try {
      final c = await SyntlyApi.setSupport(hours);
      setState(() {
        _co = c;
        _logKey++;
      });
      _toast(hours == 0 ? 'Dostęp Syntly cofnięty' : 'Syntly ma dostęp przez $hours h');
    } on SyntlyError catch (e) {
      _toast(e.message, error: true);
    }
  }

  Widget _card(String title, IconData icon, List<Widget> children) => Container(
        margin: EdgeInsets.only(bottom: 14),
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: SC.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: SC.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: SC.primary, size: 20),
            SizedBox(width: 8),
            Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ]),
          SizedBox(height: 12),
          ...children,
        ]),
      );

  Widget _cmd(String label, String cmd) => Padding(
        padding: EdgeInsets.only(top: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12, color: SC.muted)),
          SizedBox(height: 4),
          Container(
            padding: EdgeInsets.fromLTRB(12, 4, 4, 4),
            decoration: BoxDecoration(color: SC.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: SC.border)),
            child: Row(children: [
              Expanded(child: SelectableText(cmd, style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: SC.text))),
              IconButton(
                tooltip: 'Kopiuj',
                icon: Icon(Icons.copy, size: 16, color: SC.muted),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: cmd));
                  _toast('Skopiowano polecenie');
                },
              ),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (_err != null) return Center(child: Text(_err!, style: TextStyle(color: SC.danger)));
    if (_co == null) return Center(child: CircularProgressIndicator(color: SC.primary));
    final code = (_co!['enroll_code'] ?? '').toString();
    final token = code.replaceAll('-', '');
    final until = (_co!['support_until'] ?? 0) as int;
    final active = until > DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return ListView(children: [
      _card('Kod firmy – dodawanie komputerów klientów', Icons.vpn_key_outlined, [
        Row(children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(color: SC.selBg, borderRadius: BorderRadius.circular(10)),
            child: SelectableText(code,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 4, color: SC.selText)),
          ),
          SizedBox(width: 10),
          IconButton(
            tooltip: 'Kopiuj kod',
            icon: Icon(Icons.copy, color: SC.muted),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              _toast('Skopiowano kod firmy');
            },
          ),
          Spacer(),
          OutlinedButton(
            style: _outlineBtn(),
            onPressed: () async {
              final ok = await _confirm(context, 'Wygenerować nowy kod?',
                  'Stary kod przestanie działać. Komputery już przypisane zostają w Twojej firmie.',
                  action: 'Nowy kod');
              if (ok != true) return;
              try {
                final c = await SyntlyApi.regenerateCode();
                setState(() => _co = c);
              } on SyntlyError catch (e) {
                _toast(e.message, error: true);
              }
            },
            child: Text('Nowy kod'),
          ),
        ]),
        SizedBox(height: 14),
        Text(
            '1. Zainstaluj Syntly Desk na komputerze klienta.\n'
            '2. W oknie programu przy „Serwis IT” kliknij „Wpisz kod” i podaj ten kod.\n'
            '3. Komputer pojawi się u Ciebie w „Nieprzypisane”. Połączyć się z nim można tylko po ID i haśle klienta.',
            style: TextStyle(fontSize: 13, color: SC.text2, height: 1.6)),
        SizedBox(height: 8),
        Text('Wdrożenie na wielu komputerach (po instalacji, jako administrator):',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        _cmd('Windows (CMD jako administrator)',
            '"C:\\Program Files\\SyntlyDesk\\SyntlyDesk.exe" --assign --token $token --device_group_name "Nazwa grupy"'),
        _cmd('macOS (Terminal)',
            'sudo /Applications/SyntlyDesk.app/Contents/MacOS/SyntlyDesk --assign --token $token --device_group_name "Nazwa grupy"'),
        SizedBox(height: 6),
        Text('Kod chroń jak hasło: pozwala dodawać komputery do Twojej listy (nie daje dostępu do nich).',
            style: TextStyle(fontSize: 12, color: SC.muted)),
      ]),
      _card('Dostęp serwisowy Syntly', Icons.support_agent, [
        Text(
            'Syntly nie widzi Twoich urządzeń, kont ani historii. Jeśli potrzebujesz naszej pomocy, udostępnij dostęp '
            'na określony czas. Każde nasze wejście i każda zmiana zapisze się w logu poniżej. '
            'Do komputerów klientów i tak nie połączymy się bez ich ID i hasła.',
            style: TextStyle(fontSize: 13, color: SC.text2, height: 1.5)),
        SizedBox(height: 12),
        Row(children: [
          Icon(active ? Icons.lock_open : Icons.lock_outline, size: 18, color: active ? SC.greenText : SC.muted),
          SizedBox(width: 8),
          Text(active ? 'Dostęp aktywny do ${_untilLabel(until)}' : 'Brak dostępu',
              style: TextStyle(fontWeight: FontWeight.w600, color: active ? SC.greenText : SC.text2)),
          Spacer(),
          if (active)
            ElevatedButton(
                style: _primaryBtn().copyWith(backgroundColor: WidgetStatePropertyAll(SC.danger)),
                onPressed: () => _support(0),
                child: Text('Cofnij dostęp'))
          else ...[
            OutlinedButton(style: _outlineBtn(), onPressed: () => _support(1), child: Text('Na 1 h')),
            SizedBox(width: 6),
            OutlinedButton(style: _outlineBtn(), onPressed: () => _support(24), child: Text('Na 24 h')),
            SizedBox(width: 6),
            OutlinedButton(style: _outlineBtn(), onPressed: () => _support(72), child: Text('Na 3 dni')),
          ],
        ]),
      ]),
      Text('LOG DOSTĘPU SYNTLY', style: _ManagePageState._hs),
      SizedBox(height: 8),
      SizedBox(
        height: 360,
        child: _PagedTable(
          key: ValueKey('support-log-$_logKey'),
          path: '/company/support-log',
          cols: [
            _HCol('DATA', 10, (r) => _hText((r['created_at'] ?? '').toString())),
            _HCol('KTO', 9, (r) => Row(children: [
                  if (r['syntly'] == true)
                    Container(
                      margin: EdgeInsets.only(right: 6),
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: SC.selBg, borderRadius: BorderRadius.circular(6)),
                      child: Text('Syntly', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: SC.selText)),
                    ),
                  Flexible(child: _hText((r['username'] ?? '').toString())),
                ])),
            _HCol('DZIAŁANIE', 22, (r) => _hText((r['action'] ?? '').toString())),
          ],
        ),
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
      padding: EdgeInsets.only(bottom: 6, top: 14),
      child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    );

Future<bool?> _userDialog(BuildContext context, SUser? u) {
  final nick = TextEditingController(text: u?.nickname ?? '');
  final login = TextEditingController(text: u?.username ?? '');
  final email = TextEditingController(text: u?.email ?? '');
  final pass = TextEditingController();
  var isAdmin = u?.isAdmin ?? false;
  var enabled = u?.enabled ?? true;
  var resetMfa = false;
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
              if (resetMfa) body['reset_mfa'] = true;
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
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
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
                      decoration: InputDecoration(hintText: 'np. jan.kowalski')),
                  _label('E-mail (opcjonalnie)'),
                  TextField(controller: email),
                  _label(u == null ? 'Hasło' : 'Nowe hasło (zostaw puste, aby nie zmieniać)'),
                  Row(children: [
                    Expanded(child: TextField(controller: pass)),
                    SizedBox(width: 8),
                    OutlinedButton(
                        style: _outlineBtn(height: 46),
                        onPressed: () => setState(() => pass.text = _randomPassword()),
                        child: Text('Wygeneruj')),
                  ]),
                  if (pass.text.isNotEmpty)
                    Padding(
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
                            child: Text('Technik')),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                            style: _outlineBtn(on: isAdmin),
                            onPressed: () => setState(() => isAdmin = true),
                            child: Text('Administrator')),
                      ),
                    ])
                  else
                    Text('Administrator (nie możesz zmienić własnej roli)',
                        style: TextStyle(color: SC.text2)),
                  SizedBox(height: 6),
                  Text(
                      isAdmin
                          ? 'Administrator widzi wszystkie urządzenia firmy, zarządza grupami i kontami.'
                          : 'Technik widzi i łączy się tylko z urządzeniami z wybranych grup.',
                      style: TextStyle(fontSize: 12, color: SC.muted)),
                  if (!isAdmin) ...[
                    _label('Dostęp do grup'),
                    if (_c.groups.isNotEmpty)
                      Container(
                        margin: EdgeInsets.only(bottom: 4),
                        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(color: SC.selBg, borderRadius: BorderRadius.circular(10)),
                        child: InkWell(
                          onTap: () => setState(() {
                            final all = _c.groups.every((g) => groupIds.contains(g.id));
                            if (all) {
                              groupIds.clear();
                            } else {
                              groupIds.addAll(_c.groups.map((g) => g.id));
                            }
                          }),
                          child: Row(children: [
                            _checkbox(_c.groups.every((g) => groupIds.contains(g.id)), () {
                              setState(() {
                                final all = _c.groups.every((g) => groupIds.contains(g.id));
                                if (all) {
                                  groupIds.clear();
                                } else {
                                  groupIds.addAll(_c.groups.map((g) => g.id));
                                }
                              });
                            }),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text('Wszystkie grupy (${_c.groups.length})',
                                  style: TextStyle(fontWeight: FontWeight.w600, color: SC.selText)),
                            ),
                            Text('${groupIds.where((id) => _c.groups.any((g) => g.id == id)).length} z ${_c.groups.length}',
                                style: TextStyle(fontSize: 12, color: SC.muted)),
                          ]),
                        ),
                      ),
                    if (_c.groups.isEmpty)
                      Text('Najpierw utwórz grupy w zakładce Urządzenia.',
                          style: TextStyle(color: SC.muted)),
                    for (final g in _c.groups)
                      InkWell(
                        onTap: () => setState(() =>
                            groupIds.contains(g.id) ? groupIds.remove(g.id) : groupIds.add(g.id)),
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Row(children: [
                            _checkbox(groupIds.contains(g.id), () {
                              setState(() => groupIds.contains(g.id)
                                  ? groupIds.remove(g.id)
                                  : groupIds.add(g.id));
                            }),
                            SizedBox(width: 10),
                            _dot(g.colorValue),
                            SizedBox(width: 8),
                            Text(g.name),
                          ]),
                        ),
                      ),
                  ],
                  if (u != null) ...[
                    _label('Weryfikacja dwuetapowa (Google Authenticator)'),
                    Row(children: [
                      Expanded(
                        child: Text(
                            resetMfa
                                ? 'Zostanie zresetowana: przy następnym logowaniu ta osoba zeskanuje nowy kod QR.'
                                : u.mfa
                                    ? 'Włączona.'
                                    : 'Jeszcze nieskonfigurowana – kod QR pojawi się przy pierwszym logowaniu.',
                            style: TextStyle(fontSize: 13, color: resetMfa ? SC.danger : SC.text2)),
                      ),
                      if (u.mfa && !resetMfa)
                        OutlinedButton(
                            style: _outlineBtn(height: 36),
                            onPressed: () => setState(() => resetMfa = true),
                            child: Text('Resetuj (zgubiony telefon)')),
                    ]),
                  ],
                  if (u != null && !isSelf) ...[
                    _label('Sesje'),
                    Row(children: [
                      Expanded(
                        child: Text('Wyloguj tę osobę z aplikacji na wszystkich komputerach.',
                            style: TextStyle(fontSize: 13, color: SC.text2)),
                      ),
                      OutlinedButton(
                        style: _outlineBtn(height: 36),
                        onPressed: () async {
                          try {
                            await SyntlyApi.updateUser(u.id, {'logout': true});
                            _toast('Wylogowano ${u.displayName} ze wszystkich urządzeń');
                          } on SyntlyError catch (e) {
                            setState(() => err = e.message);
                          }
                        },
                        child: Text('Wyloguj wszędzie'),
                      ),
                    ]),
                    _label('Konto'),
                    Row(children: [
                      _checkbox(!enabled, () => setState(() => enabled = !enabled)),
                      SizedBox(width: 10),
                      Text('Zablokuj konto (osoba zostanie wylogowana)'),
                    ]),
                  ],
                  if (err != null) ...[
                    SizedBox(height: 12),
                    Text(err!, style: TextStyle(color: SC.danger, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Anuluj')),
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
          title: Text('Nowa firma',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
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
                    SizedBox(width: 8),
                    OutlinedButton(
                        style: _outlineBtn(height: 46),
                        onPressed: () => setState(() => pass.text = _randomPassword()),
                        child: Text('Wygeneruj')),
                  ]),
                  if (err != null) ...[
                    SizedBox(height: 12),
                    Text(err!, style: TextStyle(color: SC.danger, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            OutlinedButton(
                style: _outlineBtn(),
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('Anuluj')),
            ElevatedButton(
                style: _primaryBtn(),
                onPressed: busy ? null : save,
                child: Text('Utwórz firmę')),
          ],
        );
      }),
    ),
  );
}
