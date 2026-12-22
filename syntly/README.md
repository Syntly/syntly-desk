# Syntly Desk

Syntly Desk to klient zdalnej pomocy Syntly, zbudowany na [RustDesku](https://github.com/rustdesk/rustdesk) (AGPL-3.0).
Kod RustDeska zostaje w tym repo bez zmian. Wszystko, co nasze, jest w tym folderze i w jednym workflow:

| Plik | Co robi |
|---|---|
| `zastosuj.sh` | Przed budowaniem wpisuje nasz serwer, klucz i nazwę `SyntlyDesk`, podmienia ikony, logo i opis pliku .exe |
| `branding/generuj.py` | Rysuje ikony i logo ze znaku S (ten sam co na syntly.pl) do `branding/pliki/` |
| `../.github/workflows/syntly-desk-windows.yml` | Buduje `SyntlyDesk-<wersja>-x64.exe` na Windows (ok. 1 h) |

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
