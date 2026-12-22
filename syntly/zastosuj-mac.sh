#!/usr/bin/env bash
# Dodatkowe zmiany dla macOS. Uruchom PO syntly/zastosuj.sh.
set -euo pipefail

NAZWA="SyntlyDesk"   # = APP_NAME; macOS szuka /Applications/SyntlyDesk.app/Contents/MacOS/SyntlyDesk
BUNDLE="pl.syntly.desk"
B=syntly/branding/pliki

zamien() {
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

echo "== Nazwa i identyfikator aplikacji macOS =="
CFG=flutter/macos/Runner/Configs/AppInfo.xcconfig
zamien "$CFG" "PRODUCT_NAME = RustDesk" "PRODUCT_NAME = $NAZWA"
# Inny identyfikator niż RustDesk, żeby uprawnienia macOS (ekran, dostępność) nie mieszały się ze zwykłym RustDeskiem
zamien "$CFG" "PRODUCT_BUNDLE_IDENTIFIER = com.carriez.flutterHbb" "PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE"
python3 - "$CFG" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
s, n = re.subn(r"PRODUCT_COPYRIGHT = .*", "PRODUCT_COPYRIGHT = Syntly Desk na bazie RustDesk (c) Purslane Tech Pte. Ltd., AGPL-3.0", s)
if n != 1:
    sys.exit("BŁĄD: PRODUCT_COPYRIGHT")
open(p, "w", encoding="utf-8", newline="").write(s)
print(f"  {p}: PRODUCT_COPYRIGHT OK")
PY

python3 - flutter/macos/Runner.xcodeproj/project.pbxproj "$BUNDLE" <<'PY'
import sys
p, bundle = sys.argv[1:3]
s = open(p, encoding="utf-8").read()
stary = "PRODUCT_BUNDLE_IDENTIFIER = com.carriez.rustdesk;"
if s.count(stary) != 3:
    sys.exit(f"BŁĄD: w {p} oczekiwano 3 wystąpień {stary!r}, jest {s.count(stary)}")
open(p, "w", encoding="utf-8", newline="").write(s.replace(stary, f"PRODUCT_BUNDLE_IDENTIFIER = {bundle};"))
print(f"  {p}: identyfikator OK (Debug, Release, Profile)")
PY

echo "== build.py kopiuje usługę do .app =="
zamien build.py \
  "./build/macos/Build/Products/Release/RustDesk.app/Contents/MacOS/')" \
  "./build/macos/Build/Products/Release/$NAZWA.app/Contents/MacOS/')"

echo "== Ikony macOS =="
cp "$B/AppIcon.icns"           flutter/macos/Runner/AppIcon.icns
cp "$B/mac-icon.png"           res/mac-icon.png
cp "$B/mac-tray-dark-x2.png"   res/mac-tray-dark-x2.png
cp "$B/mac-tray-light-x2.png"  res/mac-tray-light-x2.png
# Na macOS ikona w pasku menu jest szablonem (liczy się tylko kształt), a assets/icon.png
# miałby pierwszeństwo i dałby biały kwadrat. Bez niego program bierze nasz czarny znak S.
rm -f flutter/assets/icon.png

echo "Gotowe: $NAZWA.app ($BUNDLE)"
