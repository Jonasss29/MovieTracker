# MovieTracker – Sicherheitskonzept

> Stand: 2027-01-01 · Status: **Planung**, §4.1 ist im Kern umgesetzt (ohne Oberfläche), die Umleitungen aus §4.2 im Startcode. Die technischen Details wurden in Phase 1 geprüft, Messwerte und Lücken stehen in [SPIKE-REPORT.md](SPIKE-REPORT.md).
> Ergänzt die harten Regeln in [CLAUDE.md](../CLAUDE.md) und den [Plan](PLAN.md). Abläufe und Einstellungen aus Sicht des Nutzers: [SPEC.md](../SPEC.md) §9 bis §11.

---

## 1. Was geschützt wird

**Schutzgut sind die Inhalte der Datenbank**: Titel, Notizen, Tags und vor allem **Links** (z. B. zu Streaming-Angeboten), die verraten, was und wo jemand schaut.

Nicht geschützt werden muss, **dass** MovieTracker benutzt wird. Der App-Name ist unkritisch.

## 2. Gegen wen geschützt wird

| # | Angreifer / Situation | Im Schutzumfang? |
|---|---|---|
| A1 | Jemand bekommt die Dateien in die Hand (USB-Stick verloren, Kopie des Containers, Backup) | ja |
| A2 | Ein fremder Rechner, auf dem die App lief, wird später untersucht (Besitzer, Admin, Forensik) | ja, so weit technisch möglich |
| A3 | Jemand schaut auf den Bildschirm oder sieht eine Bildschirmfreigabe/Aufnahme | teilweise |
| A4 | Andere Programme bzw. Cloud-Dienste auf dem Rechner (Zwischenablage-Verlauf, Recall, Browser-Sync) | teilweise |
| A5 | Jemand hat Zugriff auf die Dateien, während die App gesperrt ist (z. B. eingehängter Container, entsperrter Rechner) | ja, wenn App-Verschlüsselung aktiv |
| A6 | Schadsoftware / Keylogger auf dem Rechner, während die App läuft | **nein**, nicht lösbar (s. §5.5) |
| A7 | Manipulierte App-Dateien („Evil Maid“) | **nein** (s. §5.5) |
| A8 | Manipuliertes Update (GitHub-Konto übernommen, Datei oder Verbindung verfälscht) | ja, mit Grenzen (§4.10, §5.5) |

## 3. Schutzschichten im Überblick

```
┌─────────────────────────────────────────────────────────────┐
│ VeraCrypt-Container (optional, nicht Teil der App)           │  → A1, A7
│  ┌───────────────────────────────────────────────────────┐  │
│  │ App-Verschlüsselung (optional, SQLCipher)              │  │  → A1, A5
│  │  ┌─────────────────────────────────────────────────┐  │  │
│  │  │ movietracker.db                                  │  │  │
│  │  └─────────────────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
 Laufzeit: keine Spuren außerhalb des App-Ordners           → A2
 Oberfläche: Zwischenablage, Bildschirm, Links             → A3, A4
```

**VeraCrypt (oder ein anderer verschlüsselter Container) ist eine mögliche Ergänzung, keine Voraussetzung.** Viele Nutzer legen die App z. B. auf einen normalen USB-Stick oder in einen Ordner und verlassen sich **ausschließlich auf die App**. Für sie ist die App-Verschlüsselung der einzige Schutz der Inhalte (A1), und die App-Dateien selbst sind ungeschützt (A7). Das Konzept muss deshalb ohne VeraCrypt tragfähig sein. Alle Maßnahmen in §4 gelten unabhängig davon.

Wer VeraCrypt zusätzlich nutzt, bekommt zwei sich ergänzende Schichten: VeraCrypt schützt alles im Ruhezustand inklusive der App selbst. Die App-Verschlüsselung schützt die Inhalte zusätzlich, **solange der Container eingehängt ist**. In dieser Zeit kann jedes Programm des Nutzers die Dateien lesen (A5).

---

## 4. Maßnahmen im Detail

### 4.1 Daten im Ruhezustand

Beim ersten Start fragt die App, ob die Daten mit einem Passwort geschützt werden sollen, ohne Vorauswahl.

**Ohne App-Verschlüsselung:** `movietracker.db` ist eine normale SQLite-Datei im Klartext. Schutz nur durch VeraCrypt bzw. das Dateisystem.

**Mit App-Verschlüsselung:**

| Baustein | Technik |
|---|---|
| Datenbank | SQLCipher 4: jede Seite AES-256 verschlüsselt + HMAC-SHA512 (Manipulation wird erkannt). Gilt auch für Indizes und das Journal |
| Datenschlüssel (DEK) | 256 Bit zufällig (Kryptografie-Zufallsgenerator), wird SQLCipher direkt als Rohschlüssel übergeben (`PRAGMA key = "x'…'"`), damit entfällt SQLCipher's eigenes PBKDF2 |
| Passwort → Schlüssel (KEK) | Argon2id mit Salt; Ziel: Ableiten dauert ca. 0,5–1 s und läuft auch auf 8-GB-Rechnern. 256 MiB, 6 Durchgänge, 1 Thread (auf zwei Geräten gemessen: 0,56–0,76 s). Die Werte stehen je Datenbank in `bootstrap.json`, eine spätere Änderung betrifft also nur neue Schlüssel |
| Einhüllen | DEK wird mit KEK per authentifizierter Verschlüsselung (XChaCha20-Poly1305) verschlüsselt; die KDF-Parameter sind als Zusatzdaten gebunden |
| Wiederherstellungsschlüssel | 128 Bit zufällig, hüllt denselben DEK ein zweites Mal ein. Angezeigt als 28 Zeichen in Vierergruppen, ohne I, L, O und U. 12 Bit davon sind eine Prüfsumme: Ein falsches oder zwei vertauschte Zeichen fallen immer auf. 128 Bit lassen sich nicht durchprobieren, auch nicht mit Quantencomputern, und schreiben sich mit weniger Fehlern ab als 256 (56 Zeichen) |
| `bootstrap.json` | nur: Formatnummer, `encrypted`, Kennung der Datenbank, KDF-Parameter, Salt, die beiden eingehüllten DEKs, Prüfsumme. Keine Inhalte, keine Zählungen, keine Einstellungen. Die Prüfsumme unterscheidet eine beschädigte Datei von einem falschen Passwort. Gegen absichtliche Änderungen hilft sie nicht, dann passen aber die Schlüssel nicht mehr |
| Passwort ändern | DEK neu einhüllen (Millisekunden); DB bleibt unverändert. Sicherungen mit demselben DEK bekommen die neue `bootstrap.json`, sonst wären sie weiter mit dem alten Passwort lesbar. Grenze: §5.1 |
| Alles neu verschlüsseln | Neuer DEK, neues Salt und neuer Wiederherstellungsschlüssel: `sqlcipher_export` in neue Datei → prüfen → Tausch. Alte Sicherungen werden nach Rückfrage gelöscht |
| Automatische Sicherungen | Jede liegt in einem eigenen Ordner zusammen mit ihrer `bootstrap.json`, ohne die sie nicht zu öffnen wäre |
| Abbruch mitten in einer Umstellung | `movietracker.db` und `bootstrap.json` müssen zusammenpassen. Erkannt wird das an den ersten 16 Byte der Datenbank: Verschlüsselt sind sie zufällig, bleiben immer gleich und wechseln nur beim Neuverschlüsseln. Beide neuen Dateien liegen fertig daneben, bevor die erste getauscht wird. Beim Start beendet oder verwirft die App den Tausch, ohne Passwort. So lässt sich nach einem Abbruch an beliebiger Stelle entweder der alte oder der neue Stand vollständig öffnen |
| Aufräumen nach einer Umstellung | Sicherungen, die wegfallen sollen, löscht die App erst, wenn das neue Passwort die Daten wirklich geöffnet hat. Ein Merker in der Datenbank sorgt dafür, dass sie es nach einem Abbruch nachholt |
| Aktivieren nachträglich | `sqlcipher_export` in neue Datei → atomarer Tausch → Klartextdatei löschen |
| Passwortqualität und Durchprobieren | s. §4.8 |
| Schlüssel im Arbeitsspeicher | s. §4.9 |

### 4.2 Spuren auf dem Rechner (Laufzeit)

| Maßnahme | Technik |
|---|---|
| Schreiben nur in den App-Ordner | Alle Pfade aus dem Ort der ausführbaren Datei, ermittelt vom Runner; kein `path_provider` / `shared_preferences` auf Desktop. Einzige Ausnahme: ein Export in einen Ordner, den der Nutzer selbst eintippt (§4.6) |
| Fremde Schreibzugriffe umleiten | Vor Engine-Start im Runner gesetzt, Ziel ist `data/runtime/<Prozessnummer>/`. Linux: `XDG_*` (außer `XDG_RUNTIME_DIR`, darüber läuft die Verbindung zum Bildschirm), `TMPDIR`, `GSETTINGS_BACKEND=memory`, Shader-Cache aus. Windows: `TEMP`/`TMP`. Lässt sich der Ordner nicht anlegen, bleibt die Umleitung trotzdem gesetzt: Schreiben scheitert dann, statt beim Nutzer zu landen |
| Keine fremden Einstellungen für OpenSSL | Das OpenSSL in SQLCipher liest sonst eine Datei aus einem fest eingebauten Ordner oder aus `OPENSSL_CONF`. Mit einer unpassenden lässt sich die Datenbank nicht öffnen, auch nicht unverschlüsselt (gemessen). Vermutlich ließe sich über sie auch fremder Code laden (nicht ausprobiert). Der Runner lässt `OPENSSL_CONF` und `OPENSSL_MODULES` deshalb auf eine Stelle in `data/runtime/<Prozessnummer>/` zeigen, an der nichts liegt. OpenSSL nimmt das hin |
| Keine Systemdialoge | Eigener Import/Export-Dialog → keine „Zuletzt verwendet“-Einträge |
| Logs | Standardmäßig aus; nur feste Event-Codes ohne Inhalte; liegen in der DB |
| Kein Netzwerk ohne ausdrückliche Aktion | Keine Telemetrie, keine Crash-Reports, keine Abfragen im Hintergrund. Einzige Online-Funktion in 1.0 ist das Update (§4.10): Suche und Download jeweils erst nach Zustimmung. Spätere Online-Funktionen (z. B. Metadaten, PLAN §3.4) ebenfalls nur auf ausdrückliche Aktion |
| Neutraler Fenstertitel | Nie den geöffneten Titel anzeigen |
| Nachweis | Portabilitätstests (Linux: `bwrap` + `strace`, Windows: Process Monitor) in CI und vor jedem Release. Ausgenommen sind nur die Grafiktreiber von AMD und `bam` aus §5.3 |

### 4.3 Zwischenablage

Gilt für jedes Kopieren aus der App, auch für markierten Text aus einem Feld. Die normale Kopierfunktion von Flutter wird dafür ersetzt: Die App fängt ab, was Flutter selbst in die Zwischenablage legen will, und kopiert es geschützt.

| Maßnahme | Technik |
|---|---|
| Kein Verlauf / Cloud-Sync (Windows) | Kopieren über nativen Runner-Code mit den Formaten `ExcludeClipboardContentFromMonitorProcessing`, `CanIncludeInClipboardHistory = 0`, `CanUploadToCloudClipboard = 0`. Text erscheint nachweislich nicht im Verlauf; Cloud-Sync ungeprüft |
| Hinweis an Zwischenablage-Manager (Linux) | Zusätzlicher Typ `x-kde-passwordManagerHint: secret` (wird u. a. von KDE Klipper beachtet) |
| Lesen nur beim Einfügen | Flutter prüft von sich aus bei jedem Textfeld, ob Text in der Zwischenablage liegt, und liest ihn dafür unter Linux ganz. Die App fängt diese Frage ab und antwortet, ohne nachzusehen |
| Automatisches Leeren (Phase 5) | Optional nach X Sekunden, nur wenn die Zwischenablage noch den kopierten Wert enthält. Unter Linux mit einem Leerzeichen überschreiben statt nur leeren, sonst kann ein Zwischenablage-Manager den alten Text festhalten |

### 4.4 Bildschirm

| Maßnahme | Technik |
|---|---|
| Links nur im Detail | Die Liste zeigt höchstens die Domain |
| Aufnahmeschutz (Windows, **Einstellung, Standard: aus**) | `SetWindowDisplayAffinity(WDA_EXCLUDEFROMCAPTURE)`: Fenster fehlt in Screenshots ganz (geprüft), laut Microsoft auch in Bildschirmaufnahmen, Bildschirmfreigaben und Windows Recall. Nachteil: Man kann die App selbst nicht mehr per Screenshot oder Remote Desktop zeigen, deshalb schaltet der Nutzer ihn selbst ein |
| Android (später) | `FLAG_SECURE` bei aktiver Verschlüsselung |
| Sperre | Nur mit Verschlüsselung. Beim Schließen, Abmelden und Herunterfahren ist die DB zu, jederzeit von Hand mit „Sperren“. Dazu zwei **Einstellungen, beide anfangs aus**: (1) Bildschirmsperre, Ruhezustand und Bildschirm aus, zusammen ein Schalter (§4.9), (2) nach X Minuten ohne Eingabe. Minimieren sperrt nie. Die Einrichtung zeigt beide Schalter einmal direkt an |
| Beim Sperren | DB schließen, UI-Zustand verwerfen. Ausnahme: Ein ausgefülltes Fenster „Neuer Titel“ wird vorher in der verschlüsselten DB aufgehoben und nach dem Entsperren wieder gezeigt |
| Sperrbildschirm | Zeigt keine Inhalte und Zahlen. Der Aufnahmeschutz ist beim Start noch unbekannt, weil er in der DB steht. Nach dem Entsperren wird er gesetzt, bevor Inhalte erscheinen |

### 4.5 Links öffnen
Standardaktion ist **Kopieren**. „Öffnen“ ist eine bewusste Aktion. Beim ersten Mal erklärt die App vorher, dass der Browser den Link im Verlauf speichert und ggf. in ein Browser-Konto synchronisiert. Erst „Öffnen“ in dieser Frage gibt den Link weiter. Wer die Taste nur gedrückt hält, bestätigt sie nicht.

- **Nur `http://` und `https://`.** Alles andere lehnt schon der Runner ab, weil es ein Programm starten könnte.
- **Der Browser erbt nichts von der App.** Mit der Umleitung aus §4.2 lägen seine Dateien im Datenordner. Unter Windows öffnet deshalb der Explorer den Link, unter Linux startet die App `xdg-open` mit den Umgebungsvariablen von vor der Umleitung.

### 4.6 Exporte

| Fall | Verhalten |
|---|---|
| Verschlüsselung an | Export standardmäßig verschlüsselt (Argon2id + authentifizierte Verschlüsselung, eigenes Passwort oder DB-Passwort). Klartext nur nach einer Warnung |
| Verschlüsselung aus | Klartext-JSON mit Option „Export mit Passwort schützen“ |
| Ablage | `data/exports/` vorausgewählt, neutrale Dateinamen. Ein anderer Ordner lässt sich eintippen, damit ein Export nicht zusammen mit den Daten verloren geht. Die App merkt sich den Pfad nicht. Ist der Export dabei unverschlüsselt, warnt sie |
| Passwort | Exporte sind nur mit ihrem Passwort zu öffnen, nicht mit dem Wiederherstellungsschlüssel. „Passwort ändern“ und „Alles neu verschlüsseln“ ändern bestehende Exporte nicht |

### 4.7 Abhängigkeiten
Jede Abhängigkeit wird vor Aufnahme auf Datei-/Netzwerkzugriffe geprüft (`CLAUDE.md`, Harte Regeln) und mit `pubspec.lock` festgeschrieben. Zur Laufzeit lädt die App nichts nach. Einzige Ausnahme sind signierte Updates, die der Nutzer selbst startet (§4.10).

### 4.8 Schutz gegen Durchprobieren von Passwörtern (Brute Force)

Es gibt zwei Angriffswege, und eine Bremse in der App wirkt nur bei einem davon:

| Angriffsweg | Beispiel | Bremst eine Verzögerung in der App? |
|---|---|---|
| **Online** | Jemand sitzt vor der gesperrten App und tippt Passwörter | ja |
| **Offline** | Jemand kopiert `bootstrap.json` (+ `movietracker.db`) und probiert mit eigener Software und Grafikkarten | **nein**, der App-Code läuft dabei gar nicht |

Der Offline-Angriff ist der realistische: Wer an die Dateien kommt, nimmt sie mit. Deshalb sind die eigentlichen Bremsen **Argon2id und die Passwortstärke**. Eine Verzögerung in der App ist nur eine Ergänzung.

**Maßnahmen:**
1. **Argon2id-Kosten (Hauptbremse, wirkt auch offline):** Jeder Versuch kostet auf den gemessenen Geräten 0,6–0,8 s Rechenzeit **und** 256 MiB Arbeitsspeicher (Parameter: §4.1). Weil das Verfahren speicherintensiv ist, kann ein Angreifer auf Grafikkarten nur wenige Versuche parallel rechnen. Die Parameter liegen in `bootstrap.json` und werden mit der Datei mitgenommen; ein Angreifer kann sie nicht absenken, ohne dass der Schlüssel falsch wird.
2. **Passwortstärke empfehlen, nicht vorschreiben:** Stärkeanzeige mit Empfehlung (z. B. ≥ 12 Zeichen oder Passphrase aus ≥ 4 Wörtern) und Erklärung, was ein schwaches Passwort bedeutet. Technisch ist jedes Passwort erlaubt. Optional generiert die App eine zufällige Passphrase.
3. **Keine Wartezeit nach Fehlversuchen** (Entscheidung): bremst nur den Online-Weg und wäre per Neustart umgehbar.
4. **Hardwaregebundene Begrenzung** (wie bei Smartphone-PINs über TPM / Secure Enclave): auf dem Desktop **nicht möglich**, weil sie den Schlüssel an einen Rechner binden würde, was der Portabilität widerspricht. Für Android später prüfen.
5. **Später optional: Schlüsseldatei als zweiter Faktor** (Datei auf einem separaten Stick). Ohne die Datei ist Durchprobieren aussichtslos, egal wie schwach das Passwort ist.

**Größenordnung** (grobe Annahme: Angreifer schafft 1.000 Versuche/s gegen Argon2id mit 256 MiB; gilt nur für **zufällig** gewählte Passwörter, selbst ausgedachte sind deutlich schwächer):

| Passwort | Kombinationen | Zeit, bis alle durchprobiert sind |
|---|---|---|
| 6 Zeichen, Kleinbuchstaben + Ziffern | 2 · 10⁹ | ca. 25 Tage |
| 8 Zeichen, nur Kleinbuchstaben | 2 · 10¹¹ | ca. 7 Jahre |
| 4 zufällige Wörter (Wortliste mit 7.776 Wörtern) | 4 · 10¹⁵ | ca. 100.000 Jahre |
| 10 Zeichen, Groß-/Kleinbuchstaben + Ziffern | 8 · 10¹⁷ | ca. 27 Mio. Jahre |

### 4.9 Arbeitsspeicher

Im entsperrten Zustand müssen Inhalte und Datenschlüssel im Arbeitsspeicher liegen, sonst kann die App nicht arbeiten. Ziel ist, **Schlüsselmaterial** möglichst kurz und geschützt zu halten und zu verhindern, dass Speicherinhalte **auf die Festplatte** des Rechners gelangen.

| Maßnahme | Technik |
|---|---|
| SQLCipher-Speicherschutz | Seine Meldungen auf der Konsole sind abgeschaltet. `PRAGMA cipher_memory_security = ON`: SQLCipher überschreibt freigegebenen Speicher und sperrt seine Speicherseiten gegen Auslagerung (`mlock` / `VirtualLock`). Kein spürbarer Leistungsverlust. Windows: Der Runner muss vorher mit `SetProcessWorkingSetSizeEx` das Kontingent anheben, sonst scheitert ein Teil der Sperren unbemerkt |
| Schlüssel außerhalb des Dart-Speichers | DEK und KEK in nativem Speicher (per FFI) statt als Dart-Objekte; gegen Auslagerung gesperrt, nach Gebrauch überschrieben. Übergabe an SQLCipher als `PRAGMA key` aus nativem Speicher über `sqlite3_exec`, nicht als Dart-String |
| Passwort kurzlebig | Das Eingabefeld hält das Passwort zwangsläufig als Dart-String; nach dem Ableiten wird das Feld sofort geleert und nicht weiter referenziert |
| Sperren vor Ruhezustand / Bildschirmsperre | Windows: `WM_POWERBROADCAST` (`PBT_APMSUSPEND`), `WTS_SESSION_LOCK`. Beim klassischen Standby und im Ruhezustand kommen beide rechtzeitig (gemessen). Auf Geräten mit „Modern Standby“ kommt davon vor dem Schlafen nichts an, nur „Bildschirm aus“ (`GUID_CONSOLE_DISPLAY_STATE`). Deshalb sperrt die App auch darauf (SPIKE-REPORT.md §5.3). Linux: logind-Signale `PrepareForSleep` (ungeprüft) / `Lock`. App sperrt nur, wenn in den Einstellungen aktiviert, anfangs aus (§4.4) |
| Keine Absturz-Speicherauszüge | Eigene Absturzbehandlung im Runner, damit Windows Error Reporting keinen Speicherauszug ablegt, ohne die Registry zu ändern (mit vier Absturzarten geprüft) |

**Was bleibt (s. §5.2):** Inhalte in Dart-Objekten bleiben nach dem Sperren im Speicher, bis er überschrieben wird. Wird der Rechner im **entsperrten** Zustand in den Ruhezustand versetzt oder lagert das System aus, können Reste auf die Festplatte gelangen. Ein Administrator oder Schadsoftware kann den Prozessspeicher jederzeit auslesen.

### 4.10 Update aus der App

Ablauf aus Sicht des Nutzers: [SPEC.md](../SPEC.md) §12.2.

| Maßnahme | Technik |
|---|---|
| Verbindung | Nur HTTPS zu GitHub, nur nach Zustimmung, getrennt für Suche und Download. Gesendet wird nur die Anfrage nach der Datei, ohne Inhalte, `device_id` oder installierte Version |
| Signatur | Ed25519 über Version, Plattform, Dateigröße, SHA-256, Datenbankformat und die Angabe, ob das Update per Klick möglich ist. Eine Prüfsumme allein reicht nicht: Wer das GitHub-Konto übernimmt, tauscht sie mit aus. Das ist keine Code-Signierung für Windows |
| Schlüssel | Zwei öffentliche Schlüssel (Haupt- und Reserveschlüssel) fest in der App. Die privaten sind passwortgeschützt und getrennt gesichert, nie im Repo, in der CI oder in synchronisierten Ordnern. Wird einer bekannt, ersetzt ihn die nächste Version |
| Release | Die CI baut einen Entwurf, der Entwickler signiert lokal, erst dann wird veröffentlicht. Danach sind Releases unveränderlich |
| Reihenfolge | Erst Signatur und alle Angaben prüfen, dann entpacken, dann starten. Beim Entpacken entsteht nichts außerhalb des Arbeitsordners |
| Kein Zurückstufen | Gleiche und ältere Versionen werden abgelehnt, auch mit gültiger Signatur |
| Ordner | Arbeitsordner `update/` neben `data/`, also im App-Ordner. Das Hilfsprogramm fasst `data/` nicht an |

---

## 5. Lücken und Restrisiken

### 5.1 Grundsätzlich
| Risiko | Erklärung | Umgang |
|---|---|---|
| Unverschlüsselt betrieben | Ohne App-Verschlüsselung (und ohne VeraCrypt o. Ä.) liegen alle Inhalte im Klartext. Für Nutzer ohne VeraCrypt ist das der Normalfall, wenn sie nicht aktiv verschlüsseln | Einrichtungsassistent fragt beim ersten Start, ohne Vorauswahl (aktive Entscheidung); Text und Hilfe erklären das Risiko und dass eine spätere Aktivierung auf SSDs Klartextreste hinterlassen kann |
| Schwaches Passwort | Wer `bootstrap.json` hat, kann offline Passwörter durchprobieren; Argon2id bremst nur | Argon2id, Stärkeanzeige mit Empfehlung, Passphrase-Generator (§4.8); keine Pflicht |
| Altes Passwort und alte Kopie | „Passwort ändern“ lässt den DEK gleich. Wer eine frühere Kopie von `bootstrap.json` und das alte Passwort (oder den alten Wiederherstellungsschlüssel) hat, kann damit auch die aktuelle DB öffnen | Hinweis beim Ändern; „Alles neu verschlüsseln“ macht alte Kopien für die aktuelle DB wertlos. Was in der alten Kopie selbst steht, bleibt lesbar |
| Passwort + Wiederherstellungsschlüssel verloren | Daten sind unwiederbringlich weg | Deutlicher Hinweis bei Aktivierung |

### 5.2 Arbeitsspeicher
| Risiko | Erklärung | Umgang |
|---|---|---|
| Entschlüsselte Daten im RAM | Während die App entsperrt läuft, liegen Inhalte und der DEK im Speicher | nicht vermeidbar |
| Dart kann Speicher nicht zuverlässig löschen | Strings sind unveränderlich, die Speicherbereinigung kopiert Objekte; Passwort und Inhalte bleiben ggf. auch nach dem Sperren im Speicher, bis er überschrieben wird | Schlüssel in nativem Speicher, Passwort kurzlebig (§4.9); Rest dokumentieren |
| Auslagerungsdatei / Ruhezustand | Speicherinhalte können auf die Festplatte des Rechners geschrieben werden | SQLCipher-Speicherschutz (§4.9). Automatisches Sperren vor dem Ruhezustand ist anfangs **aus** (bewusste Entscheidung zugunsten der Bequemlichkeit); die Einrichtung weist darauf hin; dokumentieren |
| Absturzberichte | Windows Error Reporting kann bei einem Absturz Berichte mit Speicherauszug außerhalb des App-Ordners ablegen | eigene Absturzbehandlung (§4.9) |

### 5.3 Spuren auf fremden Rechnern
| Risiko | Erklärung | Umgang |
|---|---|---|
| Prefetch, UserAssist, Jump Lists, Shell-History, `bam`, `MuiCache`, Programminventar | Zeigen, dass MovieTracker gestartet wurde (kein Inhalt) | akzeptiert (App-Name unkritisch) |
| Grafiktreiber-Caches | Windows: AMD-Treiber legt einen Shader-Cache in `%LOCALAPPDATA%\AMD\DxCache` ab (kein Inhalt), nicht umleitbar. NVIDIA und Intel ungeprüft. Linux: umleitbar | dokumentieren |
| Grafiktreiber-Einträge in der Registry | AMD-Treiber speichert bei jedem Start den vollen Pfad der `.exe` unter `HKCU\Software\AMD\HKIDs` (kein Inhalt), nicht umleitbar | dokumentieren |
| Fremde Zwischenablage-Manager | Halten sich nicht zwingend an die Hinweise (§4.3), v. a. unter Linux | automatisches Leeren; dokumentieren |
| Jedes Programm kann die Zwischenablage lesen | Solange der Link dort liegt. Unter Windows bleibt er auch nach dem Beenden der App, unter Linux verschwindet er normalerweise mit ihr | kurze Leerungszeit; Hinweis |
| Browser-Verlauf und Browser-Sync | Nach „Link öffnen“ außerhalb der Kontrolle der App | Kopieren als Standard, Hinweis beim Öffnen |
| Link in der Liste der laufenden Programme | Nach „Link öffnen“ steht er in der Befehlszeile von `xdg-open` und meist auch des Browsers. Unter Linux können sie oft auch andere Nutzer des Rechners lesen | dokumentieren |
| Verbindung zu GitHub beim Update | Im Netzwerk und evtl. im DNS-Cache des Rechners erkennbar, GitHub sieht die IP-Adresse (kein Inhalt) | nur nach Zustimmung, Hinweis vorher |
| Aufnahmeschutz nur unter Windows | Unter Linux (insb. X11) kann jedes Programm den Bildschirm lesen | dokumentieren |

### 5.4 Dateien und Metadaten
| Risiko | Erklärung | Umgang |
|---|---|---|
| Sichtbare Metadaten | Größe und Änderungszeit von `movietracker.db`; `bootstrap.json` verrät, dass verschlüsselt wird | akzeptiert |
| Klartextreste nach nachträglicher Aktivierung | SSDs/Flash überschreiben gelöschte Blöcke nicht sofort | Hinweis: Verschlüsselung am besten direkt bei der Einrichtung aktivieren |
| Klartext-Exporte | Bei deaktivierter Verschlüsselung für jeden lesbar, der die Datei hat | Option „Export mit Passwort schützen“; deutlicher Hinweis bei einem Ziel außerhalb des App-Ordners |
| Exporte außerhalb des App-Ordners | Bleiben dort liegen, die App kann sie später weder löschen noch neu verschlüsseln | nur auf ausdrückliche Aktion, Hinweis im Dialog |

### 5.5 Außerhalb des Schutzumfangs
| Risiko | Warum nicht lösbar |
|---|---|
| Schadsoftware / Keylogger (A6) | Wer auf dem Rechner mitliest, sieht Passwort und Inhalte. Auf fremden Rechnern ist das das größte reale Risiko |
| Manipulierte App (A7) | Wer Schreibzugriff auf den App-Ordner hat, kann die Exe austauschen und z. B. das Passwort mitschneiden; die App kann sich nicht selbst vertrauenswürdig prüfen. Schutz durch einen verschlüsselten Container (z. B. VeraCrypt) oder einen Ort, an den niemand sonst schreiben kann. Ergänzend: Releases mit SHA-256-Prüfsummen, damit Nutzer ihre Kopie prüfen können. Die Signatur aus §4.10 prüft nur Updates aus der App, nicht die erste Installation und nicht den Download von Hand |
| Manipulierter Build | Wird die Datei schon vor dem Signieren verändert, ist auch das signierte Update manipuliert |
| Verschwiegene Updates | Wer das GitHub-Konto kontrolliert, kann neue Versionen zurückhalten. Wer nie sucht, erfährt ebenfalls nichts davon: Das ist die Folge des bewussten Verzichts auf automatische Suche und Erinnerungen |
| Abbruch genau während des Tauschs | Zwei Ordner lassen sich nicht in einem Schritt tauschen. Fällt in diesem Moment der Strom aus, muss der App-Ordner von Hand zurückgeschoben werden. Die Daten sind nicht betroffen |
| Abstreitbarkeit | Es ist erkennbar, dass verschlüsselte Daten existieren |

---

## 6. Nachweise (Tests)
- **Portabilitätstests** Linux/Windows: keine Änderung außerhalb des Datenordners und kein Netzzugriff, auch kein gescheiterter Versuch. Eine Gegenprobe zeigt in jedem Lauf, dass Verstöße auffallen
- **Paket-Prüfung**: keine Pfade des Rechners, der gebaut hat, in der fertigen App. Sie startet aus dem gepackten Archiv, und der Selbsttest lehnt Ordner mit Daten ab. Er verschlüsselt eigene Testdaten, auch wenn der Rechner unpassende Einstellungen für OpenSSL vorgibt
- **Klartext-Test**: Canary-Strings → Verschlüsselung an → keine Canaries in `data/`, auch nicht in Sicherungen
- **Entfernen-Test**: Eintrag endgültig entfernen → seine Inhalte stehen auch in der unverschlüsselten Datenbankdatei nicht mehr
- **Log-Test**: Canaries tauchen in keinem Log auf
- **Roundtrip-Tests**: Verschlüsselung an/aus/an, Passwort ändern, alles neu verschlüsseln, Wiederherstellungsschlüssel, Sicherung einsetzen, Export/Import
- **Abbruch-Test**: Umstellung an jeder Stelle abbrechen → alter oder neuer Stand lässt sich öffnen. Geprüft wird eine Kopie des Ordners vor jedem Dateischritt, dazu halb geschriebene Dateien, vertauschte Schritte und ein Fehler in jedem Schritt. Einen echten Stromausfall ersetzt das nicht
- **Zwischenablage-Test**: Ein zweites Programm sieht sich an, was die App kopiert hat. Unter Windows müssen alle drei Formate aus §4.3 dabei sein, und ist der Verlauf eingeschaltet, darf der Link dort nicht erscheinen. Eine Gegenprobe ohne Schutz muss erscheinen. Unter Linux muss der Hinweis dabei sein. Dass auch Textfelder diesen Weg nehmen, prüfen Widget-Tests
- **Browser-Test**: Der Link kommt an. Unter Linux enthält keine Umgebungsvariable des gestarteten Programms den Datenordner
- **Manipulations-Test**: veränderte Seite in `movietracker.db` bzw. veränderte `bootstrap.json` → sauberer Fehler, kein Datenverlust
- **Update-Test**: falsche Signatur, veränderte Datei, falsche Plattform, ältere Version, Abbruch an jeder Stelle → alte Version läuft, `data/` ist unverändert. Ohne Zustimmung kein Netzwerkzugriff
