# Syntly Desk

Syntly Desk to klient zdalnej pomocy Syntly, zbudowany na [RustDesku](https://github.com/rustdesk/rustdesk) (AGPL-3.0).
Kod RustDeska zostaje w tym repo bez zmian. Wszystko, co nasze, jest w tym folderze i w jednym workflow:

| Plik | Co robi |
|---|---|
| `zastosuj.sh` | Przed budowaniem wpisuje nasz serwer, klucz i nazwę `SyntlyDesk`, podmienia ikony, logo i opis pliku .exe |
| `branding/generuj.py` | Rysuje ikony i logo ze znaku S (ten sam co na syntly.pl) do `branding/pliki/` |
| `zastosuj-mac.sh` | Dodatkowe zmiany dla macOS (nazwa .app, identyfikator, ikony) |
| `konfiguracja/` | Podpisana konfiguracja obu aplikacji |
| `../.github/workflows/syntly-desk-windows.yml` | Buduje `SyntlyDesk-…-x64.exe` i `SyntlyDesk-Admin-…-x64.exe` |
| `../.github/workflows/syntly-desk-macos.yml` | Buduje `.dmg` obu aplikacji dla Apple Silicon i Intel |

## Dwie aplikacje z jednego buildu

| Aplikacja | Dla kogo | Tryb |
|---|---|---|
| **Syntly Desk** (`SyntlyDesk`) | klienci | tylko przychodzące: pokazuje ID i hasło, nie łączy się z innymi |
| **Syntly Desk Admin** (`SyntlyDeskAdmin`) | technicy Syntly | tylko wychodzące: nikt nie połączy się z naszym komputerem; logowanie do panelu i książka adresowa |

Różnią się tylko nazwą pliku i podpisaną konfiguracją `konfiguracja/host.txt` / `admin.txt` (wrzucaną jako `custom.txt`).
Program przyjmuje tylko konfigurację podpisaną naszym kluczem (publiczny: `konfiguracja/klucz-publiczny.txt`).

Zmiana konfiguracji: edytuj `host.json` lub `admin.json`, potem
`python3 syntly/konfiguracja/podpisz.py /ścieżka/syntly-konfig-prywatny.key` (wymaga `pip install pynacl`) i commit plików `.txt`.
**Klucza prywatnego nigdy nie wrzucaj do repo.**

## Budowanie

GitHub → Actions → **Syntly Desk - Windows** → Run workflow (gałąź `syntly`).
Builduje się też sam po zmianie w `syntly/**` i po tagu `desk-v*`.
Gotowy plik jest w zakładce uruchomienia, w sekcji Artifacts.

## Aktualizacja do nowej wersji RustDeska

```
git fetch upstream            # upstream = https://github.com/rustdesk/rustdesk
git checkout syntly
git merge upstream/master     # nasze pliki nie dotykają kodu RustDeska, więc zwykle bez konfliktów
```
Jeśli `zastosuj.sh` zgłosi błąd, RustDesk zmienił linię, którą podmieniamy: popraw tekst w skrypcie.
Zmień też `VERSION` w workflow, gdy RustDesk zmieni numer wersji.

## Licencja

AGPL-3.0, jak RustDesk. Każdy, kto dostaje od nas program, ma prawo do kodu: ten folder i to repo.
Serwer (`185.193.114.40`) i jego klucz publiczny są w każdym .exe, więc nie są tajemnicą.
Prywatny klucz serwera nigdy nie trafia do repo.
