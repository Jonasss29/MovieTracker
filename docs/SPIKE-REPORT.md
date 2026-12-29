# MovieTracker – Bericht zum Spike (Phase 1)

> Stand: 2026-12-29 · Status: **abgeschlossen**, auf Laptop und Desktop-PC gemessen
> Grundlage: [PLAN.md](PLAN.md) §6 (Phase 1) und die in [SECURITY-CONCEPT.md](SECURITY-CONCEPT.md) mit „(Spike)“ markierten Stellen.
> Der Testcode liegt auf dem Branch `spike/phase-1` und wird nicht gemergt.

## 1. Ergebnis

Die geplante Technik trägt. SQLCipher lässt sich unter Windows und Linux mitliefern, die Rückfallebene (verschlüsselte JSON-Datei) wird nicht gebraucht.

| Frage | Antwort |
|---|---|
| drift + SQLCipher ohne Systembibliothek? | Ja, auf beiden Systemen |
| Argon2id: welches Paket, wie lange? | `sodium` (natives libsodium). 256 MiB mit 6 Durchgängen: 0,57 s (Laptop) und 0,62 s (Desktop-PC) unter Windows, 0,71 s und 0,75 s unter Linux |
| Greift die Pfad-Umleitung früh genug? | Linux: ja, kein Zugriff außerhalb. Windows: ja, aber der Grafiktreiber hinterlässt zwei Spuren, die sich nicht umleiten lassen (§4) |
| Geschütztes Kopieren? | Windows: ja. Linux: Hinweis wird gesetzt, Leeren braucht einen Umweg (§5) |
| Aufnahmeschutz? | Ja, das Fenster ist in Aufnahmen unsichtbar |

**Entschieden:** `sqlite3`, `drift` und `sodium` werden aufgenommen (§6). Argon2id läuft mit 256 MiB, 6 Durchgängen und einem Thread (§3). Die App sperrt auch bei „Bildschirm aus“, abschaltbar in den Einstellungen (§5.3).

## 2. Verschlüsselte Datenbank

Geprüft mit `sqlite3` 3.9.4 (`source: sqlcipher4`) und `drift` 2.36.0. Enthalten sind SQLCipher 4.22.0, SQLite 3.55.0 und OpenSSL 4.1.1.

| Prüfung | Windows | Linux |
|---|---|---|
| `PRAGMA cipher_version` liefert eine Version | ja | ja |
| Kein SQLite-Kopf, kein Klartext in der Datei | ja | ja |
| Falscher und fehlender Schlüssel werden abgewiesen | ja | ja |
| `cipher_integrity_check` ohne Befund | ja | ja |
| Bibliothek kommt aus dem App-Ordner, OpenSSL ist enthalten | ja | ja |
| Bibliothek fehlt: App bricht ab, statt System-SQLite zu nehmen | ja | ja |

Folgen für Phase 3:
- **`PRAGMA cipher_version` bei jedem Öffnen prüfen.** Die Doku von `sqlite3` warnt, dass Dart unter Umständen still auf das System-SQLite ausweicht. Im Test geschah das nicht.
- **Linux:** Der Build auf Ubuntu 22.04 braucht glibc 2.34.
- **Windows:** Die `.exe` braucht im Flutter-Standard die VC++-Laufzeit. Mit statischer Laufzeit (`CMAKE_MSVC_RUNTIME_LIBRARY`, CMake ab 3.15) entfällt das. `libsodium.dll` braucht weiterhin `vcruntime140.dll`, die deshalb in den App-Ordner gehört.

## 3. Argon2id und Schlüssel

Median aus drei Läufen in ms, ein Thread (p=1). Beide Pakete liefern denselben Schlüssel.

**Laptop** (Ryzen 7 8840U):

| Speicher, Durchgänge | `sodium` Windows | `sodium` Linux | `cryptography` Windows | `cryptography` Linux |
|---|---|---|---|---|
| 64 MiB, t=3 | 77 | 86 | 504 | 571 |
| 128 MiB, t=3 | 149 | 192 | 1042 | 1181 |
| 256 MiB, t=3 | 326 | 437 | 2162 | 2651 |
| 256 MiB, t=5 ¹ | 473 / 490 | 633 | – | – |
| 256 MiB, t=6 ¹ | 564 / 565 | 709 | – | – |
| 256 MiB, t=8 ¹ | 754 / 772 | 913 | – | – |

¹ Im Akkubetrieb gemessen, unter Windows zwei Durchläufe. Die übrigen Zeilen entstanden im Netzbetrieb. Ein weiterer Windows-Durchlauf direkt nach einem Build lag bei t=6 bei 868 ms und ist nicht enthalten.

**Desktop-PC** (Ryzen 5 3600):

| Speicher, Durchgänge | `sodium` Windows | `sodium` Linux | `cryptography` Windows | `cryptography` Linux |
|---|---|---|---|---|
| 64 MiB, t=3 | 71 | 90 | 598 | 624 |
| 128 MiB, t=3 | 153 | 201 | 1168 | 1267 |
| 256 MiB, t=3 | 316 | 429 | 2420 | 2650 |
| 256 MiB, t=5 ² | 528 / 527 / 523 | 639 / 653 / 641 | – | – |
| 256 MiB, t=6 ² | 623 / 607 / 718 | 756 / 747 / 750 | – | – |
| 256 MiB, t=8 ² | 843 / 819 / 908 | 979 / 962 / 955 | – | – |

² Drei Durchläufe zu je drei Läufen.

- **Ergebnis:** 256 MiB, t=6, p=1. Das liegt auf beiden Geräten und Systemen im Ziel von 0,5–1 s. Mit t=8 wäre unter Linux kaum noch Abstand zur Obergrenze.
- **Einhüllen des Datenschlüssels:** XChaCha20-Poly1305 aus `sodium`. Falscher Schlüssel, veränderte Daten und veränderte KDF-Parameter werden abgewiesen, Dauer unter 1 ms. AES-256-GCM funktioniert ebenfalls, bräuchte aber ein zweites Kryptopaket.
- **Schlüssel in nativem Speicher:** Die fertige SQLCipher-Bibliothek bietet `sqlite3_key` nicht an. Es geht trotzdem: `PRAGMA key` in gesperrtem libsodium-Speicher zusammensetzen und per FFI an `sqlite3_exec` übergeben. So wird der Schlüssel nie ein Dart-String.

## 4. Schreibzugriffe außerhalb des App-Ordners

Laptop und Desktop-PC verhalten sich gleich. Beide haben AMD-Grafik.

**Linux** (`strace`, in WSL): Ohne Umleitung entstehen ein Treiber-Cache unter `~/.cache` und eine `dconf`-Datei. Mit Umleitung gibt es keinen Zugriff außerhalb. Die App läuft auch, wenn per `bwrap` nur ihr eigener Ordner beschreibbar ist.

**Windows** (Process Monitor):

| Spur | Verursacher | Inhalt | Umleitbar |
|---|---|---|---|
| `%LOCALAPPDATA%\AMD\DxCache` | Grafiktreiber | Shader-Cache, eine Datei je App | nein |
| `HKCU\Software\AMD\HKIDs` | Grafiktreiber | bei jedem Start ein Eintrag mit **vollem Pfad der `.exe`**, bleibt stehen | nein |
| Prefetch, `bam`, Programminventar | Windows | Name und Pfad der `.exe` | nein |

Filmdaten stehen in keiner dieser Spuren. Netzwerkzugriffe gab es im Mitschnitt nicht. `TEMP` und `TMP` lassen sich umleiten, im Test schrieb aber nichts dorthin.

## 5. Kurze Machbarkeitstests

### 5.1 Zwischenablage und Bildschirm
- **Windows:** Geschützt kopierter Text erscheint nicht im Verlauf (Win+V), normal kopierter schon. Die Cloud-Synchronisierung wurde nicht geprüft.
- **Linux:** Der Hinweis `x-kde-passwordManagerHint` ist für andere Programme sichtbar (X11). **Leeren genügt nicht:** Die Zwischenablage-Verwaltung der Testumgebung hielt den alten Text fest. Überschreiben mit einem Leerzeichen half. Unter Wayland ist Kopieren nur nach einer echten Eingabe erlaubt und wurde deshalb nicht geprüft.
- **Aufnahmeschutz (Windows):** Das Fenster fehlt im Screenshot ganz, es ist nicht schwarz.

### 5.2 Arbeitsspeicher und Abstürze
- **`cipher_memory_security`:** kein spürbarer Nachteil. 5000 Zeilen einfügen: 18,6 → 18,9 ms (Windows), 25,6 → 28,8 ms (Linux). Auch auf dem Desktop-PC war kein Nachteil messbar.
- **Speichersperre unter Windows:** Im Standard scheiterten 334 Sperrversuche unbemerkt, weil Windows einem Prozess nur wenig sperrbaren Speicher zugesteht. Mit `SetProcessWorkingSetSizeEx` beim Start waren es 0. Unter Linux gab es keine Fehler. Auf dem Desktop-PC ebenfalls nicht, dort wurde unter Windows nur mit angehobenem Kontingent gemessen.
- **Absturz unter Windows:** Ohne Schutz entstand ein Speicherauszug unter `%LOCALAPPDATA%\CrashDumps`. Mit Schutz blieb er bei allen vier geprüften Absturzarten aus, ohne Änderung an der Registry. Auf beiden Geräten gleich.

### 5.3 Sperre und Standby
- **Windows, Bildschirm sperren:** `WTS_SESSION_LOCK` kommt sofort.
- **Windows, „Modern Standby“ (Laptop):** Das Gerät kennt keinen anderen Standby. `PBT_APMSUSPEND` kam gar nicht, `WTS_SESSION_LOCK` erst beim **Aufwachen**. Sofort kam nur die Meldung „Bildschirm aus“ (`GUID_CONSOLE_DISPLAY_STATE`).
- **Windows, klassischer Standby (S3) und Ruhezustand (S4) (Desktop-PC):** In beiden Fällen kamen erst `WTS_SESSION_LOCK`, knapp 0,3 s später `PBT_APMSUSPEND` und direkt danach „Bildschirm aus“, alles bevor der PC schlief.
- **Linux:** `Lock` und `Unlock` von logind kommen an. `PrepareForSleep` ließ sich in WSL nicht auslösen.

**Entscheidung:** Damit die App auf allen Geräten vor dem Standby sperrt, reagiert sie auch auf „Bildschirm aus“. Nebenwirkung: Sie sperrt dann ebenfalls, wenn sich nur der Bildschirm nach einiger Zeit abschaltet. Das gehört zur Einstellung „vor Ruhezustand“, die der Nutzer ein- und ausschalten kann.

### 5.4 Fensterposition
Eigener Code im Runner stellt Größe und Position unter Windows exakt wieder her. Unter Linux klappt die Größe. Die Position kann ein Programm unter Wayland grundsätzlich nicht setzen.

## 6. Paketliste

| Paket | Version im Test | Lizenz | Wofür | Entscheidung |
|---|---|---|---|---|
| `sqlite3` | 3.9.4 | MIT | SQLCipher mitliefern und laden | freigegeben |
| `drift` | 2.36.0 | MIT | Datenbankzugriff, Migrationen | freigegeben |
| `sodium` | 4.1.2+1 | BSD-3-Clause | Argon2id, Einhüllen, gesperrter Speicher | freigegeben |
| `drift_dev`, `build_runner` | nicht getestet | – | Codegenerierung für `drift`, nur beim Entwickeln | offen, in Phase 3 einzeln zur Freigabe |
| `cryptography` | 2.9.0 | Apache 2.0 | reines Dart, 5- bis 7-mal langsamer | nicht aufnehmen |
| `window_manager` | nicht getestet | – | Fensterposition | nicht nötig, eigener Code reicht |

Hinweise:
- `sodium` ab 4.1.5 verlangt Dart 3.14. Mit dem festgeschriebenen Flutter 3.47.8 bleibt es bei 4.1.2+1.
- `sqlite3` lädt die fertige SQLCipher-Bibliothek beim Bauen herunter und vergleicht sie mit einer Prüfsumme im Paket. `sodium` baut libsodium beim Kompilieren aus mitgeliefertem Quellcode.
- `sodium` bringt weitere indirekte Pakete mit, zum Beispiel `archive` und `posix`. Diese beiden nutzt es nur beim Bauen.

## 7. Nicht geprüft
- Grafiktreiber von NVIDIA und Intel
- Echter Linux-Desktop: Grafiktreiber, Klipper, Kopieren unter Wayland, Signal vor dem Ruhezustand
- Ruhezustand (S4) auf einem Gerät mit „Modern Standby“
- Rechner mit 8 GB Arbeitsspeicher

## 8. Messbedingungen
- Laptop mit AMD Ryzen 7 8840U und Radeon 780M, gemessen am 26.12.2026.
- Desktop-PC mit AMD Ryzen 5 3600, Radeon RX 7800 XT und 32 GB Arbeitsspeicher, gemessen am 29.12.2026 im Netzbetrieb. Ein Browser blieb dabei geöffnet, gemessen wurde nur bei geringer Grundlast.
- Beide mit Windows 11. Linux: Ubuntu 22.04 in WSL2 auf demselben Gerät.
- Flutter 3.47.8, Dart 3.13.7, lokale Release-Builds. Sie dienten nur zum Messen und werden nicht weitergegeben (Ausnahme zu PLAN.md §6, Phase 0).
- Die Werte zu `cipher_memory_security` in §5.2 stammen vom Laptop und entstanden im Akkubetrieb, mit und ohne Schutz jeweils direkt nacheinander.
