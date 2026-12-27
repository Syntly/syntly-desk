#!/usr/bin/env bash
# Nakłada markę Syntly Desk na czysty kod RustDeska (przed budowaniem).
# Kod RustDeska zostaje nietknięty w repo; wszystkie zmiany robi ten skrypt,
# więc aktualizacja z upstreamu nie daje konfliktów.
# Uruchom z katalogu głównego repo, po `git submodule update --init`.
set -euo pipefail

SERWER="${SYNTLY_SERWER:-185.193.114.40}"
KLUCZ="${SYNTLY_KLUCZ:-oJdgfzoMQnteQDrGNjRS1N+fNdcJG068apCqUXpI5uQ=}"
NAZWA="SyntlyDesk"        # bez spacji: Windows używa jej w `sc create` bez cudzysłowów
NAZWA_WYSWIETLANA="Syntly Desk"
B=syntly/branding/pliki

zamien() { # plik, stary, nowy (dokładny tekst, musi wystąpić)
  python3 - "$@" <<'PY'
import sys
p, stary, nowy = sys.argv[1:4]
s = open(p, encoding="utf-8").read()
n = s.count(stary)
if n != 1:
    sys.exit(f"BŁĄD: w {p} oczekiwano 1 wystąpienia, jest {n}: {stary!r}")
open(p, "w", encoding="utf-8", newline="").write(s.replace(stary, nowy))
print(f"  {p}: OK")
PY
}

echo "== Serwer i klucz =="
CFG=libs/hbb_common/src/config.rs
zamien "$CFG" 'pub const RENDEZVOUS_SERVERS: &[&str] = &["rs-ny.rustdesk.com"];' \
              "pub const RENDEZVOUS_SERVERS: &[&str] = &[\"$SERWER\"];"
zamien "$CFG" 'pub const RS_PUB_KEY: &str = "OeVuKk5nlHiXp+APNn0Y3pC1Iwpwn44JGqrQCsWqmBw=";' \
              "pub const RS_PUB_KEY: &str = \"$KLUCZ\";"
zamien "$CFG" 'RwLock::new("RustDesk".to_owned());' \
              "RwLock::new(\"$NAZWA\".to_owned());"

echo "== Nasz serwer to nie publiczny serwer RustDeska =="
# Bez tego program pokazuje „skorzystaj z własnego serwera” i włącza limity publicznego serwera.
zamien src/common.rs \
  'pub fn using_public_server() -> bool {
    crate::get_custom_rendezvous_server(get_option("custom-rendezvous-server")).is_empty()
}' \
  'pub fn using_public_server() -> bool {
    false
}'

echo "== Nasz klucz do podpisanej konfiguracji (custom.txt: Syntly Desk / Syntly Desk Admin) =="
NASZ_KLUCZ_KONFIG="$(tr -d '[:space:]' < syntly/konfiguracja/klucz-publiczny.txt)"
zamien src/common.rs \
  'const KEY: &str = "5Qbwsde3unUcJBtrx9ZkvUmwFNoExHzpryHuPUdqlWM=";' \
  "const KEY: &str = \"$NASZ_KLUCZ_KONFIG\";"

echo "== Syntly Desk Admin: logowanie i panel urządzeń (Flutter) =="
# Nowy interfejs Admina jest w osobnym pliku; tu tylko podpinamy go zamiast strony głównej,
# gdy program działa w trybie „tylko wychodzące” (custom.txt Admina). Syntly Desk dla klienta się nie zmienia.
mkdir -p flutter/lib/syntly
cp syntly/flutter/syntly_admin.dart flutter/lib/syntly/syntly_admin.dart
cp syntly/flutter/syntly_host.dart flutter/lib/syntly/syntly_host.dart
HOME_PAGE=flutter/lib/desktop/pages/desktop_home_page.dart
# Syntly Desk dla klienta: karta „Serwis IT” (kod firmy) pod ID i hasłem
zamien "$HOME_PAGE" "import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';" \
"import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/syntly/syntly_host.dart';"
zamien "$HOME_PAGE" "      if (!isOutgoingOnly) buildPasswordBoard(context)," \
"      if (!isOutgoingOnly) buildPasswordBoard(context),
      if (isIncomingOnly) const SyntlyHostCard(),"
# Syntly Desk i Admin: własny kreator instalacji zamiast strony instalacji RustDeska
cp syntly/flutter/syntly_install.dart flutter/lib/syntly/syntly_install.dart
# Syntly Desk Admin: pasek sesji w układzie jak w TeamViewerze (część biblioteki remote_toolbar.dart)
cp syntly/flutter/syntly_toolbar.dart flutter/lib/syntly/syntly_toolbar.dart
TOOLBAR=flutter/lib/desktop/widgets/remote_toolbar.dart
zamien "$TOOLBAR" "import 'package:flutter_hbb/common/widgets/custom_scale_base.dart';" \
"import 'package:flutter_hbb/common/widgets/custom_scale_base.dart';

part '../../syntly/syntly_toolbar.dart';"
zamien "$TOOLBAR" "      BuildContext context, _ToolbarEdge edge, bool isHorizontal) {
    final List<Widget> toolbarItems = [];" \
"      BuildContext context, _ToolbarEdge edge, bool isHorizontal) {
    if (bind.isOutgoingOnly()) return _SyntlyToolbar(parent: this);
    final List<Widget> toolbarItems = [];"
INSTALL_PAGE=flutter/lib/desktop/pages/install_page.dart
zamien "$INSTALL_PAGE" "import 'package:flutter_hbb/models/state_model.dart';" \
"import 'package:flutter_hbb/models/state_model.dart';
import 'package:flutter_hbb/syntly/syntly_install.dart';"
zamien "$INSTALL_PAGE" "        page: _InstallPageBody(" \
"        page: bind.isIncomingOnly() || bind.isOutgoingOnly()
            ? const SyntlyInstallBody(key: ValueKey(label))
            : _InstallPageBody("
TAB=flutter/lib/desktop/pages/desktop_tab_page.dart
zamien "$TAB" "import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';" \
"import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/syntly/syntly_admin.dart';"
zamien "$TAB" "        page: DesktopHomePage(
          key: const ValueKey(kTabLabelHomePage),
        )));" \
"        page: bind.isOutgoingOnly()
            ? const SyntlyAdminRoot(key: ValueKey(kTabLabelHomePage))
            : DesktopHomePage(
                key: const ValueKey(kTabLabelHomePage),
              )));"

echo "== Opis pliku .exe (Windows) =="
RC=flutter/windows/runner/Runner.rc
zamien "$RC" '"CompanyName", "Purslane Tech Pte. Ltd."' '"CompanyName", "Syntly"'
zamien "$RC" '"FileDescription", "RustDesk Remote Desktop"' "\"FileDescription\", \"$NAZWA_WYSWIETLANA - zdalna pomoc Syntly\""
zamien "$RC" '"ProductName", "RustDesk"' "\"ProductName\", \"$NAZWA_WYSWIETLANA\""
python3 - "$RC" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
s, n = re.subn(r'"LegalCopyright", "[^"]*"',
               '"LegalCopyright", "Syntly Desk na bazie RustDesk (c) Purslane Tech Pte. Ltd., licencja AGPL-3.0"', s)
if n != 1:
    sys.exit("BŁĄD: LegalCopyright")
open(p, "w", encoding="utf-8", newline="").write(s)
print(f"  {p}: LegalCopyright OK")
PY

echo "== Ikony i logo =="
cp "$B/icon.ico"        res/icon.ico
cp "$B/tray-icon.ico"   res/tray-icon.ico
cp "$B/icon.png"        res/icon.png
cp "$B/mac-icon.png"    res/mac-icon.png
cp "$B/32x32.png"       res/32x32.png
cp "$B/64x64.png"       res/64x64.png
cp "$B/128x128.png"     res/128x128.png
cp "$B/128x128@2x.png"  res/128x128@2x.png
cp "$B/icon.ico"        flutter/windows/runner/resources/app_icon.ico
cp "$B/label.png"       libs/portable/src/res/label.png
cp "$B/icon.svg"        flutter/assets/icon.svg
# Te trzy RustDesk wczytuje, jeśli istnieją (mechanizm własnej marki):
cp "$B/icon-512.png"    flutter/assets/icon.png
cp "$B/logo_light.png"  flutter/assets/logo_light.png
cp "$B/logo_dark.png"   flutter/assets/logo_dark.png

echo "== Sprawdzenie =="
grep -q "\"$SERWER\"" "$CFG"
grep -q "\"$KLUCZ\"" "$CFG"
grep -q "\"$NAZWA\"" "$CFG"
if grep -q 'rs-ny.rustdesk.com' "$CFG"; then echo "BŁĄD: został serwer RustDeska"; exit 1; fi
echo "Gotowe: $NAZWA_WYSWIETLANA -> $SERWER"
