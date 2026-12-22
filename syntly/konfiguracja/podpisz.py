"""Podpisuje host.json i admin.json kluczem prywatnym Syntly -> host.txt i admin.txt (custom.txt dla aplikacji).
Użycie: python3 syntly/konfiguracja/podpisz.py /ścieżka/do/syntly-konfig-prywatny.key
Klucz prywatny NIGDY nie trafia do repo. Pliki .txt są publiczne (zawierają tylko podpisaną konfigurację).
Program sprawdza podpis kluczem publicznym z klucz-publiczny.txt (wpisywanym w kod przez zastosuj.sh).
"""
import base64, json, os, sys
from nacl.signing import SigningKey

TU = os.path.dirname(os.path.abspath(__file__))
klucz = SigningKey(base64.b64decode(open(sys.argv[1]).read().strip()))
pub = base64.b64encode(bytes(klucz.verify_key)).decode()
oczekiwany = open(os.path.join(TU, "klucz-publiczny.txt")).read().strip()
if pub != oczekiwany:
    sys.exit("BŁĄD: ten klucz prywatny nie pasuje do klucz-publiczny.txt")
for nazwa in ("host", "admin"):
    dane = json.load(open(os.path.join(TU, f"{nazwa}.json"), encoding="utf-8"))
    tresc = json.dumps(dane, separators=(",", ":"), ensure_ascii=False).encode()
    podpisane = klucz.sign(tresc)  # podpis (64 B) + treść, format libsodium crypto_sign
    open(os.path.join(TU, f"{nazwa}.txt"), "w").write(base64.b64encode(bytes(podpisane)).decode())
    print(f"{nazwa}.txt OK ({dane['app-name']}, {dane['conn-type']})")
