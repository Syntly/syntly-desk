// Syntly Desk Admin: pasek sesji w układzie jak w TeamViewerze – menu tekstowe
// (Działania, Widok, Komunikacja, Pliki i dodatki), szybkie ikony i zakończenie sesji.
// To część biblioteki remote_toolbar.dart (part), więc korzysta z tych samych akcji,
// uprawnień i podmenu co oryginalny pasek RustDeska; zmienia się tylko układ.
// zastosuj.sh kopiuje plik do flutter/lib/syntly/ i dopina go, gdy bind.isOutgoingOnly().

part of '../desktop/widgets/remote_toolbar.dart';

class _SC {
  static bool dark = false;
  static Color get bg => dark ? const Color(0xFF182230) : Colors.white;
  static Color get fg => dark ? const Color(0xFFE6EDF5) : const Color(0xFF1F2937);
  static Color get muted => dark ? const Color(0xFF9AA9BC) : const Color(0xFF5B6B7F);
  static Color get hover => dark ? const Color(0xFF243246) : const Color(0xFFF0F3F7);
  static Color get border => dark ? const Color(0xFF2B3747) : const Color(0xFFE2E8F0);
  static Color get active => dark ? const Color(0xFF5AA9E6) : const Color(0xFF2A6291);
  static const Color red = Color(0xFFDC2626);
}

class _SyntlyToolbar extends StatefulWidget {
  final _RemoteToolbarState parent;
  const _SyntlyToolbar({required this.parent});

  @override
  State<_SyntlyToolbar> createState() => _SyntlyToolbarState();
}

class _SyntlyToolbarState extends State<_SyntlyToolbar> {
  final _commKey = GlobalKey();

  _RemoteToolbarState get p => widget.parent;
  String get id => p.widget.id;
  FFI get ffi => p.widget.ffi;
  PeerInfo get pi => ffi.ffiModel.pi;
  bool get isDefaultConn => ffi.connType == ConnType.defaultConn;

  @override
  void initState() {
    super.initState();
    // Jak w TeamViewerze pasek nie chowa się sam; zwija się tylko przyciskiem ^.
    p.widget.state._pin.value = true;
  }

  // ------------------------------------------------------------ akcje RustDeska

  List<TTextMenu> _controls() => toolbarControls(context, id, ffi);

  TTextMenu? _find(List<TTextMenu> list, {String? action, String? text}) {
    for (final e in list) {
      if (e.divider) continue;
      if (action != null && e.actionId == action) return e;
      if (text != null && e.child is Text && (e.child as Text).data == translate(text)) return e;
    }
    return null;
  }

  static const _movedTexts = ['Transfer file', 'TCP tunneling', 'View camera'];

  bool _isMoved(TTextMenu e) {
    if (e.actionId == kShortcutActionScreenshot) return true;
    final c = e.child;
    if (c is Text) {
      final t = c.data ?? '';
      if (_movedTexts.any((m) => t == translate(m))) return true;
      if (t.startsWith(translate('Terminal'))) return true;
    }
    return false;
  }

  Widget _menuButton(TTextMenu e) => MenuButton(
      child: e.child, onPressed: e.onPressed, ffi: ffi, trailingIcon: e.trailingIcon);

  void _textChat() {
    RenderBox? box = _commKey.currentContext?.findRenderObject() as RenderBox?;
    Offset? initPos;
    if (box != null) {
      final pos = box.localToGlobal(Offset.zero);
      initPos = Offset(pos.dx, pos.dy + 46);
    }
    ffi.chatModel.changeCurrentKey(MessageKey(ffi.id, ChatModel.clientModeID));
    ffi.chatModel.toggleChatOverlay(chatInitPos: initPos);
  }

  Future<void> _endSession() async {
    if (await showConnEndAuditDialogCloseCanceled(ffi: ffi)) return;
    closeConnection(id: id);
  }

  // ------------------------------------------------------------ menu tekstowe

  List<Widget> _actionsMenu() {
    final list = <Widget>[];
    for (final e in _controls()) {
      if (e.divider) {
        list.add(const Divider());
      } else if (!_isMoved(e)) {
        list.add(_menuButton(e));
      }
    }
    if (isDefaultConn && ffi.ffiModel.keyboard) {
      final kb = _KeyboardMenu(id: id, ffi: ffi);
      list.addAll([
        const Divider(),
        _SubmenuButton(
          ffi: ffi,
          child: Text(translate('Keyboard Settings')),
          menuChildren: [
            kb.keyboardMode(),
            kb.localKeyboardType(),
            kb.inputSource(),
            const Divider(),
            kb.viewMode(),
            if ([kPeerPlatformWindows, kPeerPlatformMacOS, kPeerPlatformLinux].contains(pi.platform))
              kb.showMyCursor(),
            ...toolbarKeyboardToggles(ffi)
                .map((e) => CkbMenuButton(value: e.value, onChanged: e.onChanged, child: e.child, ffi: ffi)),
            ...kb.mouseSpeed(),
          ],
        ),
      ]);
    }
    return list;
  }

  List<Widget> _commMenu() {
    final voiceHidden = bind.mainGetBuildinOption(key: kOptionHideToolbarVoiceCall) == 'Y';
    final inCall = ffi.chatModel.voiceCallStatus.value == VoiceCallStatus.connected ||
        ffi.chatModel.voiceCallStatus.value == VoiceCallStatus.waitingForResponse;
    return [
      MenuButton(
          child: Text(translate('Text chat')),
          ffi: ffi,
          trailingIcon: Icon(Icons.chat_bubble_outline, size: 18, color: _SC.muted),
          onPressed: _textChat),
      if (!voiceHidden && !isWeb)
        MenuButton(
          child: Text(translate(inCall ? 'Stop voice call' : 'Voice call')),
          ffi: ffi,
          trailingIcon: Icon(inCall ? Icons.call_end : Icons.call_outlined, size: 18, color: _SC.muted),
          onPressed: () => inCall
              ? bind.sessionCloseVoiceCall(sessionId: ffi.sessionId)
              : bind.sessionRequestVoiceCall(sessionId: ffi.sessionId),
        ),
      futureBuilder(
        future: toolbarDisplayToggle(context, id, ffi),
        hasData: (data) {
          final mute = (data as List<TToggleMenu>).where((e) => e.actionId == kShortcutActionToggleMute);
          return Column(
              children: mute
                  .map((e) => CkbMenuButton(value: e.value, onChanged: e.onChanged, child: e.child, ffi: ffi))
                  .toList());
        },
      ),
    ];
  }

  List<Widget> _filesMenu() {
    final c = _controls();
    final transfer = _find(c, text: 'Transfer file');
    final tunnel = _find(c, text: 'TCP tunneling');
    final camera = _find(c, text: 'View camera');
    final shot = _find(c, action: kShortcutActionScreenshot);
    TTextMenu? terminal;
    for (final e in c) {
      if (!e.divider && e.child is Text && ((e.child as Text).data ?? '').startsWith(translate('Terminal'))) {
        terminal = e;
      }
    }
    final rec = ffi.recordingModel;
    final recVisible = !isWeb &&
        bind.mainGetLocalOption(key: kOptionHideRecordingButton) != 'Y' &&
        (rec.start || ffi.ffiModel.permissions['recording'] != false);
    return [
      if (transfer != null) _menuButton(transfer),
      futureBuilder(
        future: toolbarDisplayToggle(context, id, ffi),
        hasData: (data) {
          final clip = (data as List<TToggleMenu>).where((e) =>
              e.actionId == kShortcutActionToggleEnableFileCopyPaste ||
              e.actionId == kShortcutActionToggleDisableClipboard);
          return Column(
              children: clip
                  .map((e) => CkbMenuButton(value: e.value, onChanged: e.onChanged, child: e.child, ffi: ffi))
                  .toList());
        },
      ),
      const Divider(),
      if (shot != null) _menuButton(shot),
      if (recVisible)
        MenuButton(
          child: Text(translate(rec.start ? 'Stop session recording' : 'Start session recording')),
          ffi: ffi,
          trailingIcon: Icon(rec.start ? Icons.stop_circle_outlined : Icons.fiber_manual_record_outlined,
              size: 18, color: rec.start ? _SC.red : _SC.muted),
          onPressed: () => rec.toggle(),
        ),
      if (tunnel != null || terminal != null || camera != null) const Divider(),
      if (tunnel != null) _menuButton(tunnel),
      if (terminal != null) _menuButton(terminal),
      if (camera != null) _menuButton(camera),
    ];
  }

  Widget _textMenu(String label, List<Widget> Function() children, {Key? key}) {
    return MenuBar(
      style: MenuStyle(
        backgroundColor: const MaterialStatePropertyAll(Colors.transparent),
        elevation: const MaterialStatePropertyAll(0),
        padding: const MaterialStatePropertyAll(EdgeInsets.zero),
        shadowColor: const MaterialStatePropertyAll(Colors.transparent),
      ),
      children: [
        SubmenuButton(
          key: key,
          menuStyle: _ToolbarTheme.defaultMenuStyle(context),
          style: ButtonStyle(
            padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
            minimumSize: const MaterialStatePropertyAll(Size(0, 36)),
            foregroundColor: MaterialStatePropertyAll(_SC.fg),
            overlayColor: MaterialStatePropertyAll(_SC.hover),
            shape: MaterialStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
          ),
          menuChildren: children().map((e) => _buildPointerTrackWidget(e, ffi)).toList(),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(fontSize: 14, color: _SC.fg)),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, size: 18, color: _SC.muted),
          ]),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ szybkie ikony

  Widget _icon(IconData icon, String tooltip, VoidCallback? onTap, {Color? color, bool on = false}) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        hoverColor: _SC.hover,
        onTap: onTap == null
            ? null
            : () {
                _menuDismissCallback(ffi);
                onTap();
              },
        child: Container(
          width: 38,
          height: 36,
          alignment: Alignment.center,
          decoration: on
              ? BoxDecoration(color: _SC.hover, borderRadius: BorderRadius.circular(8))
              : null,
          child: Icon(icon, size: 21, color: onTap == null ? _SC.border : (color ?? (on ? _SC.active : _SC.fg))),
        ),
      ),
    );
  }

  Widget _sep() => Container(width: 1, height: 24, margin: const EdgeInsets.symmetric(horizontal: 6), color: _SC.border);

  List<Widget> _quickIcons() {
    final c = _controls();
    final cad = _find(c, action: kShortcutActionSendCtrlAltDel);
    final transfer = _find(c, text: 'Transfer file');
    final restart = _find(c, action: kShortcutActionRestartRemote);
    final refresh = _find(c, action: kShortcutActionRefresh);
    final shot = _find(c, action: kShortcutActionScreenshot);
    final privacyState = PrivacyModeState.find(id);
    final privacy = isDefaultConn && (pi.features.privacyMode || privacyState.isNotEmpty)
        ? toolbarPrivacyMode(privacyState, context, id, ffi)
        : <TToggleMenu>[];
    return [
      if (cad != null) _icon(Icons.keyboard_outlined, 'Wyślij Ctrl + Alt + Del', cad.onPressed),
      if (transfer != null) _icon(Icons.drive_file_move_outline, 'Transfer plików', transfer.onPressed),
      if (restart != null) _icon(Icons.restart_alt, 'Uruchom ponownie komputer klienta', restart.onPressed),
      if (privacy.isNotEmpty)
        _icon(
          Icons.desktop_access_disabled_outlined,
          privacy.first.value ? 'Wyłącz czarny ekran' : 'Włącz czarny ekran',
          privacy.first.onChanged == null ? null : () => privacy.first.onChanged!(!privacy.first.value),
          on: privacy.first.value,
        ),
      if (refresh != null) _icon(Icons.refresh, 'Odśwież ekran', refresh.onPressed),
      if (shot != null) _icon(Icons.photo_camera_outlined, 'Zrzut ekranu', shot.onPressed),
    ];
  }

  @override
  Widget build(BuildContext context) {
    _SC.dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: _SC.bg,
      elevation: 2,
      shadowColor: Colors.black26,
      child: Container(
        height: 46,
        width: double.infinity,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _SC.border))),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Theme(
          data: p.themeData(),
          child: Row(children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _textMenu('Działania', _actionsMenu),
                  _SyntlyViewMenu(
                      id: id, ffi: ffi, state: p.widget.state, setFullscreen: p._setFullscreen, fg: _SC.fg, muted: _SC.muted, hover: _SC.hover),
                  _textMenu('Komunikacja', _commMenu, key: _commKey),
                  _textMenu('Pliki i dodatki', _filesMenu),
                  _sep(),
                  ..._quickIcons(),
                ]),
              ),
            ),
            Obx(() {
              final privacyState = PrivacyModeState.find(id);
              if ((privacyState.isEmpty || allowDisplaySwitchInPrivacyMode(pi, privacyState.value)) &&
                  pi.displaysCount.value > 1) {
                return _MonitorMenu(id: id, ffi: ffi, edge: _ToolbarEdge.top, setRemoteState: p.widget.setRemoteState);
              }
              return const SizedBox.shrink();
            }),
            _icon(Icons.chat_bubble_outline, 'Czat', _textChat),
            _sep(),
            Obx(() => _icon(
                  stateGlobal.fullscreen.isTrue ? Icons.fullscreen_exit : Icons.fullscreen,
                  stateGlobal.fullscreen.isTrue ? 'Wyjdź z trybu pełnoekranowego' : 'Tryb pełnoekranowy',
                  () => p._setFullscreen(!stateGlobal.fullscreen.isTrue),
                )),
            _icon(Icons.expand_less, 'Zwiń pasek', () => p.collapse.value = true),
            _sep(),
            Tooltip(
              message: 'Zakończ sesję',
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: _endSession,
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    border: Border.all(color: _SC.red),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: const [
                    Icon(Icons.close, size: 18, color: _SC.red),
                    SizedBox(width: 6),
                    Text('Zakończ', style: TextStyle(color: _SC.red, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Menu „Widok”: te same pozycje co ustawienia ekranu RustDeska, ale jako menu tekstowe.
class _SyntlyViewMenu extends _DisplayMenu {
  final Color fg, muted, hover;
  const _SyntlyViewMenu({
    required super.id,
    required super.ffi,
    required super.state,
    required super.setFullscreen,
    required this.fg,
    required this.muted,
    required this.hover,
  });

  @override
  State<_DisplayMenu> createState() => _SyntlyViewMenuState();
}

class _SyntlyViewMenuState extends _DisplayMenuState {
  @override
  Widget build(BuildContext context) {
    final w = widget as _SyntlyViewMenu;
    List<Widget> children() {
      final list = <Widget>[
        _screenAdjustor.adjustWindow(context),
        viewStyle(customPercent: _customPercent),
        imageQuality(),
        codec(),
        if (this.ffi.connType == ConnType.defaultConn)
          _ResolutionsMenu(id: widget.id, ffi: widget.ffi, screenAdjustor: _screenAdjustor),
        if (showVirtualDisplayMenu(this.ffi) && this.ffi.connType == ConnType.defaultConn)
          _SubmenuButton(
            ffi: widget.ffi,
            menuChildren: getVirtualDisplayMenuChildren(this.ffi, this.id, null),
            child: Text(translate('Virtual display')),
          ),
        if (this.ffi.connType == ConnType.defaultConn) cursorToggles(),
        const Divider(),
        toggles(),
      ];
      final privacyModeState = PrivacyModeState.find(this.id);
      if (this.ffi.connType == ConnType.defaultConn &&
          (this.pi.features.privacyMode || privacyModeState.isNotEmpty) &&
          (this.ffiModel.keyboard || privacyModeState.isNotEmpty)) {
        final privacyModeList = toolbarPrivacyMode(privacyModeState, context, this.id, this.ffi);
        if (privacyModeList.isNotEmpty) {
          list.addAll([
            const Divider(),
            _SubmenuButton(
                ffi: widget.ffi,
                child: Text(translate('Privacy mode')),
                menuChildren: privacyModeList
                    .map((e) => CkbMenuButton(value: e.value, onChanged: e.onChanged, child: e.child, ffi: this.ffi))
                    .toList()),
          ]);
        }
      }
      return list;
    }

    return MenuBar(
      style: MenuStyle(
        backgroundColor: const MaterialStatePropertyAll(Colors.transparent),
        elevation: const MaterialStatePropertyAll(0),
        padding: const MaterialStatePropertyAll(EdgeInsets.zero),
        shadowColor: const MaterialStatePropertyAll(Colors.transparent),
      ),
      children: [
        SubmenuButton(
          menuStyle: _ToolbarTheme.defaultMenuStyle(context),
          style: ButtonStyle(
            padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
            minimumSize: const MaterialStatePropertyAll(Size(0, 36)),
            foregroundColor: MaterialStatePropertyAll(w.fg),
            overlayColor: MaterialStatePropertyAll(w.hover),
            shape: MaterialStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
          ),
          menuChildren: children().map((e) => _buildPointerTrackWidget(e, widget.ffi)).toList(),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Widok', style: TextStyle(fontSize: 14, color: w.fg)),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, size: 18, color: w.muted),
          ]),
        ),
      ],
    );
  }
}
