# MovieTracker – Umsetzungsplan

> Stand: 2027-01-01 · Status: **Phase 4 läuft** (Kernfunktionen, §6), die Schritte 1 bis 4 sind erledigt. Phase 3 ist abgeschlossen. Phase 1 ist mit der Messung auf dem zweiten Gerät ganz abgeschlossen ([SPIKE-REPORT.md](SPIKE-REPORT.md))
> Grundlage: das ursprüngliche Projekt-Briefing (nur lokal, nicht Teil des Repos; Verweise wie „Briefing §6“ beziehen sich darauf). Dieser Plan hält fest, was in der Planungsphase zusätzlich entschieden wurde und in welcher Reihenfolge gebaut wird. Wo er vom Briefing abweicht, steht die Begründung dabei.
> Sprache der Projektdokumente: Deutsch, Bezeichner englisch im Code-Format. Code, Kommentare, Commits: Englisch.

---

## 1. Entscheidungen aus der Planungsphase

| Thema | Entscheidung |
|---|---|
| Technologie | wie Briefing §2 (Flutter, Dart, drift + SQLCipher, Argon2id, gen-l10n) |
| Datenbank | **SQLite + drift + SQLCipher bestätigt** nach Vergleich mit Document Stores (Isar, Hive, ObjectBox, Sembast, Realm: schwache/fehlende Verschlüsselung, unsichere Wartung) und einer verschlüsselten JSON-Datei. Die JSON-Datei ist **Rückfallebene**, falls sich SQLCipher unter Linux nicht sauber mitliefern lässt (Spike) |
| Sprache & Theme | **Abweichung von Briefing §2/§8:** 1.0 nur auf **Deutsch** und nur im **Dark Mode**. Englisch und Light Mode kommen vielleicht später. Die Architektur ist von Anfang an darauf vorbereitet (s. §3.5) |
| Einrichtungsassistent | **Abweichung von Briefing §6:** Beim ersten Start wird „Daten mit Passwort schützen?“ abgefragt, **ohne Vorauswahl**. Der Nutzer muss aktiv Ja oder Nein wählen; der Text erklärt kurz Nutzen und Risiko |
| Design | **entschieden** (2026-12-28): ruhige Tabelle mit Seitenleiste, Design „Blaue Stunde“, Schrift Figtree. Verbindliche Werte und Regeln: [design/DESIGN.md](design/DESIGN.md). Als zweites, umschaltbares Design kommt „Violette Stunde“ vor 1.0 dazu |
| Titelleiste | die des Systems, eingefärbt wie der obere Rand des Himmels, ohne zusätzliches Paket. Unter Windows 10 nur dunkel, unter Linux bestimmt je nach Oberfläche das System die Farbe |
| Filme / Serien | Schalter **Beides · Filme · Serien** in der Kopfzeile. „Beides“ zeigt eine gemischte Liste (s. §3.2) |
| Bilder/Poster | keine Poster. **Gezeichnete Cover**, die die App selbst aus dem Titel erzeugt, kommen als Einstellung vor 1.0 (anfangs aus) |
| Kacheln | **Abweichung von Briefing §7:** entfallen, weil sie ohne Bilder nichts bringen. Vielleicht später. An ihre Stelle tritt „Fenster teilen“ (s. §3.3) |
| Löschen | **Abweichung von Briefing §7:** erst nach Rückfrage an derselben Stelle, danach weiterhin mit Rückgängig. Schützt vor versehentlichem Löschen, ohne einen Dialog zu öffnen |
| Statistiken | nicht im MVP, aber nicht ausgeschlossen. Sinnvolle Auswertungen später prüfen (s. §4) |
| Seh-Historie (jeder Fortschritt) | nicht gewünscht |
| Erscheinungstermine | Optionales voraussichtliches Erscheinungsdatum für noch nicht erschienene Filme/Serien und für neue Folgen bei `awaiting_episodes`. Eigener Tab „Demnächst“, neu Erschienenes steht dort oben (s. §3.4). Von der ersten 0.x-Version an dabei |
| Aufnahmeschutz (Windows) | Einstellung, Standard: aus |
| Automatisch sperren | Nur mit Passwortschutz, beide Einstellungen anfangs aus: (1) Bildschirmsperre, Ruhezustand und Bildschirm aus als **ein** Schalter, (2) nach X Minuten ohne Eingabe. **Abweichung von Briefing §6:** Minimieren sperrt nie. Schließen und Herunterfahren schließen die Datenbank immer |
| Passwort ändern | tauscht nur das Passwort (§2.4). Dazu eine eigene Aktion **„Alles neu verschlüsseln“** mit neuem Datenschlüssel, falls das alte Passwort bekannt geworden ist |
| Einstellungen | **Abweichung von Briefing §8:** Akzentfarbe, Standardansicht, Standardsortierung und Standardfilter entfallen, weil Design und Tabs das schon festlegen. Neu ist „Start mit“: der Tab, mit dem die App startet. Die Breite der Seitenleiste ist fest |
| Bewertung | NULL = keine Bewertung, sonst 0–10 in 0,1er-Schritten. Gespeichert als Ganzzahl in Zehnteln (`rating_tenths` 0–100), damit spätere Umstellung (0,5er / Sterne) nur die Anzeige betrifft |
| Status | `watchlist`, `watching`, `paused`, `awaiting_episodes` (nur Serien: alles Erschienene gesehen, wartet auf neue Folgen), `dropped`, `watched` |
| Rewatch | Durchgänge mit optionalem Datum werden erfasst, Anzahl = Zahl der Durchgänge (s. §4) |
| App-Name | „MovieTracker“ bleibt (auch Exe-Name). Zu schützen sind die **Inhalte der DB**, insbesondere Links |
| Dateinamen | **Abweichung von Briefing §3.2:** Die Datenbank heißt `movietracker.db` statt `vault.db`. Sie liegt ohnehin neben der Exe, ein neutraler Name verbirgt nichts und „vault“ wirkt eher auffällig. **Exporte** bleiben neutral benannt, weil sie ohne Ordner-Kontext weitergegeben werden |
| Linux | **WSL (Ubuntu) und GitHub-Repo mit Actions**, beides ab Phase 0 |
| Repo & Weitergabe | Repo wird **am Ende von Phase 0 öffentlich** (kostenlose Actions-Minuten, Branch-Schutz, Secret Scanning). Vorher: Lizenz, zweisprachige README, Dokumente auf Veröffentlichung geprüft. Issues aus, solange keine Rückmeldungen von außen gewünscht sind. App wird persönlich weitergegeben. **GitHub Releases** ab der ersten 0.x-Version, mit SHA-256-Prüfsummen, ab Phase 7 dazu eine signierte Beschreibung für Updates aus der App |
| Branches | `main` ist immer grün; gearbeitet wird auf kurzlebigen Branches je Schritt (z. B. `phase-3/data-dir`), zurück per Pull Request mit grüner CI und **Rebase and merge** (kleine Commits bleiben einzeln erhalten). Kein `dev`-Branch: Releases sind Tags auf `main` (`v1.0.0`). Der Spike (Phase 1) liegt auf `spike/phase-1` und wird nie gemergt |
| Privatsphäre des Entwicklers | **Der volle Name des Nutzers darf nirgends landen**: nicht in Code, Doku, Commits (Autor = GitHub-noreply-Adresse), Testdaten, Pfaden, Build-Artefakten. Persönliches nur in `CLAUDE.local.md` und `.claude/settings.local.json` (beide per `.gitignore` ausgeschlossen). Das ursprüngliche Briefing bleibt lokal; dauerhaft Gültiges steht ohne persönliche Angaben in `SPEC.md` und `CLAUDE.md` |
| Doku | Deutsch, im Repo: `SPEC.md`, `CLAUDE.md`, `docs/`. README zweisprachig (Deutsch/Englisch) |
| Lizenz | **PolyForm Strict 1.0.0**. Kann später geöffnet werden (z. B. GPLv3), solange der Nutzer alleiniger Rechteinhaber ist → keine fremden Beiträge ohne Zustimmungsvereinbarung |
| Code-Signierung | keine. README erklärt SmartScreen-Hinweis und „Zulassen“; Releases mit SHA-256-Prüfsummen. Updates aus der App haben eine eigene Signatur, die nur die App prüft (SECURITY-CONCEPT.md §4.10) |
| Updates | **per Klick aus der App, ab 1.0** (SPEC.md §12.2): Der Nutzer sucht und stimmt zu, laden, prüfen, tauschen und neu starten macht die App. Das gilt für jede Version, auch für Major. Grund: Muss man Ordner von Hand ersetzen, unterbleiben Updates. Keine automatische Suche und keine Erinnerung. Von Hand geht es weiterhin: `app-windows/` bzw. `app-linux/` ersetzen, `data/` bleibt. Ältere App-Versionen verweigern mit klarer Meldung das Öffnen einer DB mit neuerem Schema |
| Versionen | Semantic Versioning, Tags `vMAJOR.MINOR.PATCH`. **Patch:** nur Fehlerbehebungen, Datenbankformat unverändert, Rückkehr zur vorigen Version gefahrlos. **Minor:** neue Funktionen, das Datenbankformat darf sich ändern und wird automatisch umgestellt; ältere Versionen öffnen die Daten danach nicht mehr. **Major:** große Neuerungen. Auch hier stellt die App die Daten selbst um, der Nutzer muss nichts tun. **0.x:** Testversionen vor dem ersten richtigen Release, frühestens nach Phase 4. **1.0** erscheint erst, wenn die App wirklich fertig ist (s. §6) |
| Flutter SDK | stable, festgeschrieben auf eine Version (Phase 0: 3.47.8; in der CI per `FLUTTER_VERSION`). Windows: `C:\dev\tools\flutter`, Paket-Cache `C:\dev\tools\pub-cache` (`PUB_CACHE`, damit der Benutzerpfad nicht in generierte Dateien gerät). WSL: `~/tools/flutter`. Analytics von Flutter und Dart überall aus |
| Automatische Sicherung | Vor jeder Schema-Migration, vor dem Ausschalten der Verschlüsselung und vor jedem Import legt die App eine Kopie in `data/backups/` an, zusammen mit der passenden `bootstrap.json`. Die drei neuesten bleiben. Klartext-Kopien werden beim Aktivieren der Verschlüsselung gelöscht |
| Datenübernahme | Einmalige Übernahme aus einer früheren, privaten Version (s. §2.5) |

---

## 2. Abweichungen und Ergänzungen zum Briefing

> Alle Punkte 2.1–2.8 vom Nutzer freigegeben (2026-10-27).

### 2.1 Durchgehendes Grundgerüst statt Schicht für Schicht
Briefing §11.3 baut Schicht für Schicht, Packaging kommt zuletzt. Neu: Zuerst entsteht ein **durchgehendes Minimal-Gerüst** (DB → Liste → Anlegen → **gepacktes zip/tar.gz** → Portabilitätstest auf beiden Systemen). Danach wachsen Features einzeln durch alle Schichten.
**Grund:** Datenordner-Ermittlung (`<exe>/../data`) und Pfad-Umleitung lassen sich nur im gepackten Layout echt prüfen.

### 2.2 Eine zentrale Stelle für alle Schreibzugriffe
Die UI schreibt nie direkt in die DB. Jede Änderung läuft durch eine Schicht mit Kommandos (`updateItem`, `setStatus`, `deleteItem`, …). Diese Schicht setzt `updated_at`, macht Soft-Deletes (auch für `media_tags`) und ist später der Anknüpfungspunkt für den Sync.
**Grund:** Sync-Regeln aus Briefing §5 werden an einer Stelle erzwungen statt in jedem Screen.

### 2.3 Kern als reines Dart-Paket
Monorepo: `packages/core` (Domäne, drift-Schema, Repository, Import/Export, Krypto, ohne Flutter) und `app/` (Flutter-UI, Runner, Plattformcode), dazu `tools/`.
**Grund:** schnelle Tests mit `dart test`, wiederverwendbar für Android und CLI-Werkzeuge, Trennung UI/Domäne technisch erzwungen.

### 2.4 Schlüsselarchitektur: Datenschlüssel einhüllen
Briefing §6 leitet den DB-Key direkt aus dem Passwort ab und will gleichzeitig einen Wiederherstellungsschlüssel. Das geht so nicht zusammen. Neu:
- Die DB wird mit einem **zufälligen Datenschlüssel** verschlüsselt.
- Dieser liegt in `bootstrap.json` zweimal **eingehüllt** (verschlüsselt): einmal mit dem Argon2id-Schlüssel aus dem Passwort, einmal mit dem Wiederherstellungsschlüssel.
- Passwort ändern = nur neu einhüllen (ohne `PRAGMA rekey` der ganzen DB). Weil der Datenschlüssel dabei gleich bleibt, öffnen eine alte `bootstrap.json` und das alte Passwort auch die aktuelle DB. Dafür gibt es „Alles neu verschlüsseln“ (SECURITY-CONCEPT.md §4.1).
- `bootstrap.json` enthält damit: `encrypted`, KDF-Parameter, Salt, eingehüllte Schlüssel, dazu eine eigene Formatnummer, eine Prüfsumme und die Kennung der Datenbank, zu der sie gehört. Die Schema-Version entfällt dort (steht in der DB als `user_version`).

### 2.5 Datenübernahme als lokaler Konverter statt App-Feature
Daten aus einer früheren, privaten Version werden einmalig über einen lokalen Konverter ins **JSON-Exportformat** gebracht und über den normalen Backup-Import übernommen. Der Konverter ist nicht Teil dieses Repos.
**Grund:** kein Code für ein Altformat in der App; der Backup-Import wird nebenbei mit echten Daten getestet.

### 2.6 Verschlüsselung: Kern früh, UI später
Öffnen mit oder ohne Schlüssel, Einhüllen und `sqlcipher_export` entstehen in Phase 3 in der Datenschicht. Assistent, Auto-Sperre und Einstellungen dazu kommen in Phase 6, vor 1.0. Frühere 0.x-Versionen speichern unverschlüsselt und sind nur für Testdaten gedacht.

### 2.7 Rollback-Journal statt WAL, Instanzsperre
`journal_mode = DELETE`: im Ruhezustand nur eine Datei, kein Shared Memory, robust auf exFAT/FAT in VeraCrypt-Containern. Eine Sperrdatei (`data/.lock`) verhindert, dass zwei Instanzen gleichzeitig auf die DB zugreifen. Gesperrt wird sie über das Betriebssystem. Es hebt die Sperre mit dem Ende des Prozesses auf, auch nach einem Absturz. Ob die Datei da ist, sagt deshalb nichts aus.

### 2.8 Windows-Portabilitätstest automatisiert
Process Monitor per Kommandozeile (Mitschnitt → CSV → Auswertung nur der eigenen Prozesse) statt Snapshot-Vergleich + manueller Checkliste. Braucht Admin-Rechte. Ablauf und Regeln: §6, Phase 3.

---

## 3. Design (Phase 2)

Das Design entstand in Runden mit klickbaren Entwürfen, jeweils eine Entscheidung nach der anderen, und wurde zum Schluss als Wegwerf-App in Flutter geprüft. Ergebnis: [design/DESIGN.md](design/DESIGN.md). Dort stehen Farben, Maße und Gestaltungsregeln, hier nur die Anforderungen und was daraus für Plan und Datenmodell folgt.

### 3.1 Prüffälle für jeden Entwurf
Gelten weiter für jede neue Ansicht. Jeder Entwurf muss zeigen, wie diese vier Abläufe funktionieren und wie viele Schritte sie brauchen:

| Ablauf | Anforderung |
|---|---|
| Link holen | Eintrag finden und Link kopieren (geschützt, s. [SECURITY-CONCEPT.md](SECURITY-CONCEPT.md)), möglichst ohne Maus |
| Fortschritt nachtragen | Folge / Staffel / Position schnell ändern, Rückgängig möglich |
| Merkliste pflegen | Neuen Titel mit minimalen Angaben erfassen |
| Stöbern / Auswählen | Überblick über Merkliste / Gesehenes, filtern, sortieren |

Außerdem: adaptiv (breites Fenster ↔ schmales Fenster / Android), Dark Mode (Farben mit Bedeutung zusätzlich auf hellem Grund prüfen, s. §3.5), Grenzfälle (sehr lange Titel, leere Liste, viele Einträge).

### 3.2 Trennung Filme / Serien
Entschieden: ein Schalter mit drei Stellungen in der Kopfzeile, **Beides · Filme · Serien**. Er gilt für die Liste und alle Tabs. Die Schnellsuche findet immer beides, bei gleich guten Treffern steht der gewählte Typ oben. „Beides“ heißt nicht „Alle“, weil direkt darunter der Tab „Alle“ steht. Bei „Filme“ entfällt der Tab „Wartet auf Folgen“.

### 3.3 Hauptfenster
Entschieden: ruhige Tabelle, der Eintrag öffnet sich als Seitenleiste.
- **Fenster teilen:** Die Seitenleiste bleibt auf Wunsch stehen und folgt der Auswahl. Im breiten Fenster ist das anfangs an, im mittleren aus, die App merkt sich die Wahl je Fenstergröße. Im schmalen Fenster füllt der Eintrag das ganze Fenster.
- **Tabs:** Alle, Schaue ich, Merkliste, Demnächst, Wartet auf Folgen, Pausiert, Gesehen, Abgebrochen. Die App startet auf „Schaue ich“. Jeder Tab merkt sich Auswahl, Sortierung und Position.
- **Sortierung je Tab:** „Schaue ich“, „Gesehen“ und „Abgebrochen“ nach zuletzt gesehen, „Merkliste“ nach zuletzt gemerkt, „Wartet auf Folgen“ nach Termin, „Pausiert“ nach Beginn der Pause, „Alle“ nach zuletzt geändert.
- **Neue Links bei Serien:** Oft kommt mit jeder Folge ein neuer Link. Nach „+1“ bietet die App deshalb „Neuen Link einfügen“ an, aber nur bei Titeln, die schon einen Link haben.

### 3.4 Erscheinungstermine
Entschieden:
- **Erfassung:** eintippen, mindestens Monat und Jahr, optional der Tag. Verstanden werden z. B. `3/27`, `März`, `14.3.27`, `morgen`. Fehlt das Jahr, ist das nächste mögliche gemeint.
- **Erschienen oder nicht** wird aus dem Datum abgeleitet, es gibt keinen eigenen Status. Ist nur der Monat bekannt, gilt der Titel erst nach dessen Ende als erschienen.
- **Merkliste:** Noch nicht Erschienenes steht dort in einem eigenen, eingeklappten Abschnitt. Dazu zählen auch Titel, von denen nur ein künftiges Jahr bekannt ist. Unter „Demnächst“ stehen sie nicht.
- **`awaiting_episodes`:** Was erwartet wird, ergibt sich aus dem Stand. „S4 F1“ heißt: wartet auf Staffel 4. Eine eigene Bezeichnung ist nicht nötig.
- **Tab „Demnächst“:** oben neu Erschienenes, dann nach Monaten, zuletzt Serien ohne Termin.
- **Neu erschienen** bleibt ein Titel, bis der Nutzer anfängt zu schauen oder den Hinweis ausblendet.
- **Hinweise:** **nur innerhalb der App**, als Zahl am Tab („2 neu“). Keine System-Benachrichtigungen.
- **Später:** Daten optional über einen Metadatendienst ergänzen (nur auf ausdrückliche Aktion, Briefing §7).

### 3.5 Sprache und Theme: jetzt Deutsch + Dark, vorbereitet für Englisch + Light
Damit Englisch und Light Mode später ohne Umbau dazukommen:
- **Texte:** Von Anfang an ausschließlich über ARB-Dateien (`gen-l10n`), zunächst nur `app_de.arb`. Keine Texte im Code (Lint + Test).
- **Formate:** Datum, Zahlen, Bewertungen über `intl` mit der aktiven Sprache, nicht hartcodiert („12.03.2027“, „8,5“).
- **Pseudo-Sprache für Tests:** Eine Test-Sprache, die jeden Text verfremdet und verlängert (z. B. „[Ŝţåţûš ~~~]“), macht vergessene hartcodierte Texte und zu knappe Layouts sichtbar. Wichtig, weil englische und deutsche Texte unterschiedlich lang sind.
- **Farben:** Nur über semantische Design-Tokens (z. B. `surface`, `textPrimary`, `accent`) in einer `ThemeExtension`, nie direkt im Widget. Light Mode ist dann ein zweiter Satz Token-Werte.
- **Austauschbares Design:** Farben, Rundungen, Zeilenhöhen und Schrift gehören zusammen zu einem Design. „Violette Stunde“ und mögliche weitere sind dann nur ein weiterer Satz Werte.
- **Helle Fassung:** Die Entwürfe sind dunkel. Wo Farben Bedeutung tragen (Hinweise, Favorit, Fehler), wurde geprüft, dass derselbe Farbton auch auf hellem Grund lesbar wäre.
- **Einstellungen:** Das Design steht von Anfang an mit seinem Namen in den Einstellungen („Design: Blaue Stunde“), auch solange es das einzige ist. Sprache und Hell/Dunkel erscheinen erst, wenn es eine Auswahl gibt. Speicher dafür ist in `settings` vorgesehen.

---

## 4. Datenmodell – Änderungen gegenüber Briefing §5

Verbindlich mit allen Feldern, Grenzen und Regeln ist [SPEC.md](../SPEC.md) §2. Hier steht, was sich gegenüber dem Briefing geändert hat und warum.

- `media_items.status`: `watchlist | watching | paused | awaiting_episodes | dropped | watched`. `awaiting_episodes` nur bei `type = series` (Validierung im Kern).
- **Neu `media_items.status_changed_at`**: Zeitpunkt des letzten Statuswechsels. Kostet nichts und ermöglicht Anzeigen wie „seit 8 Monaten pausiert“ oder „seit 2 Jahren auf der Merkliste“.
- `media_items.rating` → `rating_tenths INTEGER NULL` (0–100).
- **Neu: Jahr**: vierstellig, darf fehlen. Film = Erscheinungsjahr, Serie = Startjahr. Bei noch nicht Erschienenem kommt es aus dem Termin, solange niemand ein anderes einträgt. Gleicher Titel mit anderem Jahr ist kein Duplikat.
- **Notiz und Sonstiges**: Die **Notiz** ist eine Zeile und steht auch in der Liste. **Neu: Sonstiges** ist beliebig lang und steht nur im Eintrag.
- **Neu: Erscheinungstermin**: Datum mit Genauigkeit (Monat oder Tag; mindestens Monat + Jahr) und ob der Nutzer den Hinweis „neu erschienen“ ausgeblendet hat. Ohne eigene Bezeichnung, was erscheint, ergibt sich aus dem Stand (s. §3.4).
- **Stand**: „S1 F9“ heißt, Folge 9 ist die aktuelle oder nächste, nicht die zuletzt gesehene. Bei `watched` ist „zuletzt gesehen“ immer das Datum des letzten Durchgangs.
- **Bewusst nicht dabei**: Laufzeit, Folgen je Staffel, Originaltitel, Anbieter, mehrere Links, Regie und Besetzung.
- **Neu `viewings`**: `id` (UUID), `media_id`, `completed_on` (Datum, NULL = unbekannt), `created_at`, `updated_at`, `deleted_at`.
  - Anzahl der Durchgänge = Zahl der nicht gelöschten Zeilen.
  - Wechsel auf `watched` → die App legt sofort einen Durchgang mit dem Datum von heute an. Das Datum lässt sich danach ändern (SPEC.md §4.4).
  - Rewatch = Status wieder auf `watching`, nach Abschluss neuer Durchgang.
  - Frühere Durchgänge mit oder ohne Datum nachtragbar.
- `media_tags`: zusätzlich `created_at`, `updated_at`, `deleted_at` (Soft-Delete für Sync).
- `settings`: zusätzlich `device_id` (UUID, beim ersten Start erzeugt), Vorbereitung für Sync.
- **Neu `removed_records`**: was von endgültig Entferntem bleibt (Art, `id`, `deleted_at`). So müssen Titel, Typ und Status in den anderen Tabellen nie leer sein dürfen.

**Statistiken (später, nicht im MVP):** Mit diesem Modell sind ohne weitere Datenerfassung möglich: Anzahl je Status und Typ, Durchgänge pro Jahr, häufigste Rewatches, Bewertungsverteilung, Tags nach Häufigkeit, „Aufräum-Hinweise“ (lange pausiert, lange auf der Merkliste). Statistiken, die jeden Fortschritt bräuchten (z. B. Folgen pro Woche), sind bewusst nicht möglich.

---

## 5. Datenschutz und Sicherheit

Vollständiges Sicherheitskonzept mit Schutzmaßnahmen, Technik und Restrisiken: [SECURITY-CONCEPT.md](SECURITY-CONCEPT.md).

---

## 6. Phasen

Nach jeder Phase und innerhalb der Phasen 3–7 nach jedem größeren Schritt: alle Tests + Portabilitätstests ausführen, Ergebnis berichten, auf Freigabe zum Push warten. Commits auf dem Arbeitsbranch brauchen keine eigene Freigabe.

### Phase 0 – Umgebung
- Flutter SDK (stable), Visual Studio 2022 mit „Desktopentwicklung mit C++“
- WSL mit Ubuntu (22.04, wegen glibc-Kompatibilität), darin Flutter, `bwrap`, `strace`
- Process Monitor (Sysinternals)
- `git init`, `.gitignore` ergänzen (u. a. `build/`, `.dart_tool/`, Test-Artefakte; persönliche Dateien sind bereits ausgeschlossen), `.gitattributes` (LF), GitHub-Repo, CI-Grundgerüst (Linux- + Windows-Job)
- Git für dieses Repo: `user.name` = GitHub-Benutzername, `user.email` = GitHub-noreply-Adresse; auf GitHub „Keep my email address private“ und „Block command line pushes that expose my email“ aktivieren
- **Lokale Hooks** `pre-commit` + `commit-msg` (liegen in `.git/hooks`, werden nicht versioniert, Muster in `.git/hooks/privacy-patterns`): brechen den Commit ab, wenn der volle Name oder die echte E-Mail-Adresse in Dateinamen, geänderten Inhalten (auch binär), Autor/Committer oder der Commit-Message vorkommt
- Veröffentlichung vorbereiten: `LICENSE.md`, zweisprachige `README.md`, Dokumente geprüft. Dann schaltet der Nutzer das Repo selbst auf öffentlich; danach Branch-Schutz für `main`, nur „Rebase and merge“, Secret Scanning, Issues aus
- Release-Builds entstehen nur in der CI, nicht lokal (Flutter/Dart können Build-Pfade in Binaries einbetten, z. B. in Stacktraces oder Debug-Infos). Ausnahme: lokale Builds zum Messen und Ausprobieren, sie werden nie weitergegeben. Prüfung der Artefakte s. Phase 3

**Abnahme:** `flutter doctor` grün für Windows (Host) und Linux (WSL); CI läuft auf einem leeren Projekt durch.

### Phase 1 – Spike (Wegwerf-Code)
Klärt drei Risiken mit einer Mini-App (Fenster auf, verschlüsselte DB anlegen, Datensatz schreiben, beenden):
1. drift + SQLCipher **mitgeliefert** auf Windows und Linux (keine Systembibliothek nötig)?
2. Argon2id: welches Paket, wie lange dauert das Ableiten bei sinnvollen Parametern?
3. Greift die Pfad-Umleitung im nativen Runner früh genug? Was schreiben Grafiktreiber trotzdem?

Außerdem: Machbarkeit des geschützten Kopierens und des Aufnahmeschutzes für das Fenster (SECURITY-CONCEPT.md §4.3, §4.4).

**Abnahme:** kurzer Bericht mit Messwerten → feste Paketliste zur Freigabe. Weil der Spike-Branch nie gemergt wird, kommen Bericht und Status über einen eigenen Doku-Pull-Request nach `main`.

### Phase 2 – Spezifikation & Design
Drei Pull Requests in dieser Reihenfolge. Das Design kommt zuerst, weil Screens und Erscheinungstermine in der SPEC davon abhängen.

1. **Design:** klickbare Mockups nach §3, jeweils gegen die Prüffälle aus §3.1. Eine Entscheidung je Runde: Hauptfenster → Trennung Filme/Serien → Eintrag (Detail, Bearbeiten, Schnellerfassung) → Erscheinungstermine → Optik → Gegenprobe in Flutter als Wegwerf-App auf dem Branch `spike/phase-2-design` (wird nie gemergt). **Erledigt**, Ergebnis in [design/DESIGN.md](design/DESIGN.md)
2. **`SPEC.md`:** Datenmodell, Screens, Abläufe, Settings, Fehlerverhalten. **Erledigt**, Ergebnis in [SPEC.md](../SPEC.md)
3. **`CLAUDE.md`:** harte Regeln, Projektstruktur, wann ein Pull Request fertig ist. **Erledigt**, Ergebnis in [CLAUDE.md](../CLAUDE.md)

Einstellungen, Einrichtungsassistent, Sperrbildschirm und Import/Export werden in Phase 2 nur in der SPEC beschrieben. Ihre Mockups entstehen im gewählten Stil vor Phase 5 bzw. 6.

Mockups sind HTML-Dateien und bleiben lokal. Nur das gewählte Design liegt in `docs/design/`.

**Abnahme:** SPEC und Designrichtung freigegeben.

### Phase 3 – Grundgerüst
Monorepo (`core`, `app`, `tools`), Lints, l10n, Datenordner, Runner-Umleitung, Instanzsperre, Schreib-Kommandos, DB öffnen mit/ohne Schlüssel + Einhüllen, Migrationen, Selbsttest-Modus, **Packaging-Skripte**, Portabilitätstests (lokal + CI), Prüfung der gepackten Artefakte auf eingebettete lokale Pfade und persönliche Daten. Dazu die Befehle zum Bauen und Testen in `CLAUDE.md`.

Sechs Schritte, jeder ein eigener Pull Request:

| | Schritt | Inhalt | Stand |
|---|---|---|---|
| 1 | Projekt anlegen | `packages/core`, `app/`, `tools/`, Lints, ARB-Dateien, Prüfskript, Tests in der CI | erledigt |
| 2 | Datenordner | Pfade, `--data-dir`, Umleitung im Runner, Instanzsperre, schlichter Fehlerbildschirm | erledigt |
| 3 | Packen | zip und tar.gz, Selbsttest-Modus, Prüfung der Artefakte auf lokale Pfade | erledigt |
| 4 | Portabilitätstests | Linux mit `bwrap` und `strace`, Windows mit Process Monitor, lokal und in der CI | erledigt |
| 5 | Datenbank im Kern | Schema, Migrationen, Kommandos, öffnen mit und ohne Schlüssel, Einhüllen. Zwei Pull Requests: erst Datenbank und Kommandos, dann die Verschlüsselung | erledigt |
| 6 | Erster Durchstich | einen Eintrag anlegen und anzeigen, im gepackten Stand. Dazu die Schrift, die Tests mit der Pseudo-Sprache und die Umleitung für OpenSSL | erledigt |

**Packen** (`dart run tools/bin/package.dart`): baut die App, prüft sie, packt sie mit dem `tar` des Systems und startet sie aus dem fertigen Archiv. Erst wenn alles stimmt, liegt es in `dist/`. Im Archiv steckt der Ordner `MovieTracker/` mit `app-windows/` bzw. `app-linux/`, die Lizenz liegt darin. Geprüft wird:
- **Lokale Pfade:** Alle Dateien werden nach Pfaden des Rechners durchsucht, der gebaut hat. Persönliche Daten kennt der Rechner der CI nicht, und aus dem Repo halten sie die Hooks fern. Ausgenommen sind Pfade, die schon in den fertigen Bibliotheken von Flutter, SQLCipher und Microsoft stehen. Sie stammen von deren Build-Servern. Dazu eine Stelle in der Schriftdatei, die nur zufällig wie ein Pfad aussieht. `libsodium.dll` entsteht dagegen auf dem Rechner, der baut, und nennt dessen Ordner. Beim Packen wird dieser Pfad überschrieben.
- **VC++-Laufzeit:** Sie fehlt auf manchen Windows-Rechnern und steckt deshalb in der `.exe`. Braucht eine Datei sie trotzdem, muss sie im Paket liegen. Das gilt für `vcruntime140.dll`, die `libsodium.dll` braucht.
- **Start:** mit eigenem, ungültigem und nicht beschreibbarem Datenordner, mit einem Ordner voller Daten, mit unpassenden Einstellungen für OpenSSL, normal, als zweite App und nach einem Absturz. Damit ist auch der Runner getestet. Normal und nach einem Absturz startet die App wie beim Nutzer, alles andere prüft der Selbsttest (SPEC.md §12.1). Unter Windows schließt die Prüfung am Ende das Fenster, unter Linux fehlt dafür ein Werkzeug.

**Portabilitätstest** (`dart run tools/bin/portability.dart`): entpackt das Archiv aus `dist/` und spielt alle Startfälle von oben noch einmal durch, diesmal unter Beobachtung. Die App darf nur ihren Datenordner ändern, auch nicht `app-windows/` oder `app-linux/`, und das Netz nicht benutzen.
- **Linux:** `strace` zeichnet jeden Zugriff auf. In einem zweiten Durchgang macht `bwrap` alles außer den Datenordnern schreibgeschützt, und die App muss trotzdem laufen.
- **Windows:** Process Monitor zeichnet auf. Nur er läuft mit Admin-Rechten. Der Mitschnitt enthält auch andere Programme und wird sofort nach der Auswertung gelöscht.
- **Gescheiterte Versuche zählen mit**, denn auf einem anderen Rechner könnten sie gelingen. Ebenso das Öffnen zum Schreiben, weil Windows Änderungen über den Arbeitsspeicher nicht einzeln meldet.
- **Ausnahmen** gibt es nur für die drei Stellen unter Windows, die in SECURITY-CONCEPT.md §5.3 stehen. Der Test nennt sie in jedem Ergebnis. Die Liste in `tools/lib/changes.dart` wird nur nach Freigabe erweitert.
- **Gegenprobe:** In jedem Lauf ändert ein Hilfsprogramm absichtlich etwas Verbotenes. Fehlt das in der Aufzeichnung, ist der Test rot.
- **Process Monitor in der CI** kommt bei jedem Lauf frisch von Microsoft, weil es dort nur die neueste Version gibt und sie nicht weitergegeben werden darf. Gestartet wird er nur mit gültiger Signatur von Microsoft. Ist der Download gestört, ist die CI rot.

**Datenbank im Kern** (`packages/core`):
- **Zugang** nur über `MediaLibrary`. Jedes Kommando wird ganz oder gar nicht gespeichert und merkt sich, wie es sich zurücknehmen lässt. In Phase 3 entstanden anlegen, Felder ändern, Status ändern und löschen, der Rest in Phase 4, Schritt 1.
- **Anlegen und Umstellen** geschehen in einer Datei daneben. Sie ersetzt `movietracker.db` erst, wenn sie vollständig und geprüft ist. Bricht etwas ab, gilt die alte Datei. Vor dem Umstellen entsteht eine Sicherung.
- **Fehler** kommen übersetzt aus dem Kern, denn SQLite zitiert in seinen Meldungen den Befehl samt Inhalten.
- **Erzeugter Code:** `drift_dev` schreibt ihn, anders als die Texte aus den ARB-Dateien liegt er im Repo. Der erste Lauf dauert eine halbe bis anderthalb Minuten, und ohne ihn ließe sich nach dem Klonen nichts bauen.

**Verschlüsselung im Kern** (`packages/core`, SECURITY-CONCEPT.md §4.1):
- **Vor dem Öffnen** sagt `MediaLibrary.stateOf`, ob es Daten gibt und ob sie gesperrt sind. Die App legt sie erst danach mit `create` an, auf Wunsch gleich verschlüsselt.
- **Umstellungen** (`encrypt`, `decrypt`, `encryptAgain`, `changePassword`, `changeRecoveryKey`) laufen mit geöffneter Bibliothek. Andere Kommandos warten so lange, Rückgängig funktioniert danach weiter. Scheitert eine Umstellung, bleiben die alten Daten offen.
- **Argon2id, Entsperren und Umschreiben** laufen in eigenen Isolates, damit das Fenster bedienbar bleibt. Der Schlüssel wandert dabei nur im nativen Speicher weiter.
- **Bauen:** `sodium` übersetzt libsodium beim ersten Bau und braucht dafür unter Linux einen C-Compiler und `make`.

**Erster Durchstich** (`app/`):
- **Start:** sperrt den Datenordner, legt die Datenbank an oder öffnet sie und zeigt sie an. Gefragt wird noch nicht, die Daten sind also unverschlüsselt (§2.6). Die Fehler aus SPEC.md §13.1 haben eine Meldung, nur „zu wenig Arbeitsspeicher“ nicht, weil das erst beim Entsperren vorkommt. „Sicherung einsetzen“, „Neu beginnen“ und das Entsperren folgen in Phase 6, „Nach Updates suchen“ in Phase 7.
- **Ansicht:** ein Feld für den Titel, Film oder Serie, eine schlichte Liste. Sie ist als vorläufig gekennzeichnet und wird in Phase 4 durch das Hauptfenster ersetzt.
- **Liste:** `MediaLibrary.watchItems` schickt sie nach jeder Änderung neu. Mit den Streams von drift ginge das nicht, weil sie enden, wenn eine Umstellung der Verschlüsselung die Datenbank austauscht.
- **Schrift:** Figtree 2.002 von [Google Fonts](https://github.com/google/fonts/tree/main/ofl/figtree), eine Datei für alle Stärken, mit Lizenztext. Flutter lädt am Desktop kein WOFF2. Die Symbolschrift von Flutter ist nicht dabei, denn Symbole sind selbst gezeichnet ([design/DESIGN.md](design/DESIGN.md) §3).
- **Pseudo-Sprache:** Die Tests zeigen jede Ansicht und jede Meldung verfremdet und verlängert, auch im kleinsten Fenster mit 200 % Textgröße. Neue Texte kommen von selbst dazu, neue Ansichten nicht.

**Einen Stand vor dem Merge ausprobieren:** Die CI hängt das Archiv für 3 Tage an den Lauf des Pull Requests. Das Repo ist öffentlich, angemeldete GitHub-Nutzer können es laden. Deshalb geschieht das erst nach der Prüfung auf lokale Pfade.

**Regeln, die Werkzeuge prüfen.** Jeder Verstoß macht die CI rot:

| Regel | Geprüft durch |
|---|---|
| kein `print` | Lint `avoid_print` |
| Oberfläche schreibt nur über die Kommandos | `packages/core` gibt die Datenbank nicht nach außen, Lint `implementation_imports` verbietet den Umweg |
| Kern ohne Flutter | `packages/core` hängt nicht von Flutter ab, seine Tests laufen mit `dart test` |
| nur freigegebene Pakete | Prüfskript: Liste der erlaubten direkten Pakete. Alle Pakete kommen von pub.dev oder aus Flutter, Ersetzen (`dependency_overrides`) ist verboten |
| kein `path_provider`, kein `shared_preferences` | Prüfskript über `pubspec.lock`, damit auch indirekt nicht |
| auch sonst keine Ausgabe auf der Konsole, z. B. `debugPrint` oder `stdout` | Prüfskript |
| keine Texte im Code | Prüfskript, dazu Tests mit der Pseudo-Sprache (§3.5) |
| keine Farben direkt im Widget | Prüfskript |
| Zwischenablage und Netz nur an je einer Stelle | Prüfskript |
| Textfelder nur als `EntryField`, damit ihr Kopieren geschützt ist | Prüfskript |
| der erzeugte Code für die Datenbank ist aktuell | Prüfskript: erzeugt ihn neu und vergleicht |

Die Lints, die eine dieser Regeln sichern, lassen sich im Code nicht abschalten, auch das prüft das Skript. Es liegt in `tools/` und braucht kein zusätzliches Paket. Es sucht nach Mustern im Code und findet deshalb nicht jeden Umweg.

**Abnahme:** gepacktes zip/tar.gz kann einen Eintrag anlegen und anzeigen; beide Portabilitätstests grün; Artefakte frei von lokalen Pfaden.

### Phase 4 – Kernfunktionen
Hauptfenster nach freigegebenem Design, Liste mit „Fenster teilen“, Suche/Filter/Sortierung, Detail/Bearbeiten mit Validierung, Schnellaktionen, Durchgänge, Tags, Schnellerfassung, Tab „Demnächst“, Löschen + Rückgängig, geschütztes Kopieren.

Acht Schritte, jeder ein eigener Pull Request. Die Schritte 2 und 5 haben zwei, weil sie sonst zu groß wären:

| | Schritt | Inhalt | Stand |
|---|---|---|---|
| 1 | Kern | Kommandos für Stand, nächsten Schritt, Durchgänge und Tags, Termine auswerten, Eingaben verstehen | erledigt |
| 2a | Fenster und Rahmen | Design-Tokens, Himmel, Titelleiste, Kopfzeile mit Schalter, Tabs, drei Fensterstufen, Fenstergröße und -position merken | erledigt |
| 2b | Liste, nur lesend | Spalten, Sortierung, Filter nach Tag und Favoriten, Auswahl | erledigt |
| 3 | Neuer Titel | Fenster mit allen Feldern, Hinweis unten mit „Rückgängig“ | erledigt |
| 4 | Kopieren und Links öffnen | geschützte Zwischenablage, Strg+C und Strg+V, nativer Code für beide Systeme, auch für den Browser | erledigt |
| 5a | Eintrag lesen | Seitenleiste mit allen Werten, Fenster teilen, Knöpfe für den Link, „Öffnen“ mit dem Hinweis beim ersten Mal | erledigt |
| 5b | Eintrag ändern | jeder Wert an Ort und Stelle, Favorit, Tags, Durchgänge, Kasten „Neu erschienen“ | erledigt |
| 6 | Schnellaktionen | „+1“, nächster Schritt, Ändern in der Zeile, Löschen, Tasten | offen |
| 7 | Schnellsuche | Strg+K | offen |
| 8 | „Demnächst“ und Abnahme | Tab, Abschnitt „Noch nicht erschienen“ in der Merkliste, Selbsttest über alle Kommandos, Widget-Tests der vier Abläufe | offen |

- **Kern zuerst, abweichend von §2.1:** Die SPEC beschreibt die Kommandos genau genug, und die Schritte mit Oberfläche werden dadurch kleiner. Was nur das Lesen betrifft (Suche, Filter, Sortierung), entsteht weiter mit seiner Ansicht.
- **Reihenfolge:** „Neuer Titel“ kommt früh, damit sich die App bald füllen lässt. Das geschützte Kopieren kommt vor dem Eintrag, weil es auch für markierten Text in Feldern gilt.
- **Nicht in Phase 4:** Tags umbenennen, zusammenführen und löschen sowie das Menü in der Kopfzeile. Beides gehört zu den Einstellungen in Phase 5.

**Kern** (`packages/core`):
- **Zusammen rückgängig:** Ein Kommando kann sich an die Änderung davor hängen, wenn beide denselben Eintrag betreffen. Das braucht die Leiste nach „Fertig gesehen“ (SPEC.md §4.4).
- **Eingaben:** `text_input.dart` versteht, was der Nutzer tippt. Ob ein Wert erlaubt ist, prüft weiter das Kommando. Monatsnamen, „gestern“, „heute“ und „morgen“ übergibt die App, denn im Kern stehen keine Texte.
- **Tags** vergleicht Dart statt SQLite, weil SQLite Groß- und Kleinschreibung nur von A bis Z kennt.

**Fenster und Rahmen** (`app/`):
- **Erscheinen:** Größe und Position liegen in der Datenbank. Deshalb wartet das erste Bild, bis sie offen ist, höchstens aber eine Sekunde. Danach erscheint das Fenster in der normalen Größe. Lässt sich die Größe nicht lesen oder speichern, startet und endet die App trotzdem.
- **Runner:** Ein eigener Kanal `movietracker/window` je System (`window_channel`) setzt das Fenster, färbt die Titelleiste und liest unter Windows die Einstellung für weniger Bewegung. Der Selbsttest ändert die Größe und liest sie zurück.
- **Himmel:** wird beim Start einmal in einem eigenen Isolate berechnet und dann nur gestreckt ([design/DESIGN.md](design/DESIGN.md) §7).
- **Was noch nichts tut, fehlt:** Suchfeld, Menü und „Demnächst“ kommen mit ihrem Schritt. Ihr Platz in der Kopfzeile bleibt frei, damit dann nichts springt.
- **Testdaten:** `packages/core/tool/sample_data.dart` füllt einen neuen Ordner unter `.test-artifacts/` mit erfundenen Titeln. Das Skript öffnet nie vorhandene Daten.

**Liste** (`packages/core`, `app/`):
- **Lesen:** Der Kern liefert alle Einträge mit ihren Tags auf einmal. Nach einer Änderung liest er nur den betroffenen Eintrag neu.
- **Filtern und Sortieren** liegen im Kern und laufen in Dart, nicht in SQLite: SQLite kennt weder Umlaute noch Akzente, und die feste Reihenfolge während der Änderungen gibt es nur in der App.
- **Stelle in der Liste:** wird in Zeilen gemerkt, nicht in Pixeln, weil die Zeilen je nach Fenster verschieden hoch sind.
- **„Heute“ und „gestern“:** Die App vergleicht jede Minute das Datum. Ein Wecker auf Mitternacht ginge nach dem Ruhezustand nach.

**Neuer Titel** (`app/`):
- **Kein eigener Bildschirm (Route),** sondern eine Schicht im Hauptfenster. Nur so liegt der Hinweis unten auch nach Strg+Enter darüber. Die Liste darunter bekommt solange weder Tasten noch Vorleseprogramme.
- **Ein Formular hält alle Eingaben,** auch die, die der gewählte Status gerade nicht zeigt. Geprüft wird mit denselben Regeln wie beim Speichern, sie liegen im Kern.
- **Entwurf:** steht in `settings`, mit jedem Datum auch der Tag, an dem es getippt wurde. Sonst wäre „gestern“ beim nächsten Start ein anderer Tag. Gesichert wird er beim Beenden und immer, wenn das Fenster den Fokus verliert. Windows beendet die App beim Herunterfahren, ohne sie zu fragen.
- **Felder:** `EntryField` ist der Baustein für alle Textfelder. Die Felder für Datum, Zahl und Tags (`app/lib/input/`) nutzt der Eintrag genauso.
- **Kommt später:** Ändern in der Zeile und die Knöpfe (Schritt 6), die Marke „neu“ und „in 3 Wochen“ (Schritt 8).

**Kopieren und Links öffnen** (`app/lib/desktop/`, `desktop_channel` in beiden Runnern):
- **Eine Stelle für die Zwischenablage:** Nur `clipboard.dart` darf sie benutzen, und Textfelder gibt es nur als `EntryField`. Beides prüft `rules`.
- **Flutter selbst** fragt bei jedem Textfeld und bei jeder Rückkehr ins Fenster, ob Text in der Zwischenablage liegt, und liest ihn dafür unter Linux ganz. Diese Frage beantwortet die App immer mit Ja, ohne nachzusehen. Deshalb steht „Einfügen“ auch bei leerer Zwischenablage im Menü.
- **Ausschneiden** entfernt den Text erst, wenn das Kopieren geklappt hat.
- **Browser:** Er darf die Umleitung aus dem Runner nicht erben, sonst landen seine Dateien in `data/runtime/`, unter Linux sogar ein leeres Profil. Unter Windows öffnet deshalb der Explorer den Link. Unter Linux startet die App `xdg-open` mit den Umgebungsvariablen, die sie selbst beim Start bekommen hat. Nur so findet es auch den Browser, den der Nutzer eingestellt hat.
- **Ohne Explorer** (andere Oberfläche unter Windows) lässt sich kein Link öffnen. Dann kommt die Meldung aus SPEC.md §13.2.
- **Prüfen:** `--self-test=clipboard` und `--self-test=<Link>` (SPEC.md §12.1). In der CI laufen beide immer, unter Windows auch mit dem längsten erlaubten Link (4.096 Zeichen). Auf einem Rechner, an dem jemand arbeitet, prüft `package.dart` das Kopieren nur mit `--clipboard` und öffnet unter Windows nie den Browser. Unter Linux steht ein Skript an der Stelle von `xdg-open`.
- **Kommt später:** Knopf „Link kopieren“ in der Zeile und „Auch Folge +1“ nach einem neuen Link (Schritt 6).

**Eintrag** (`app/lib/item_sheet/`):
- **Drei Plätze, ein Widget:** neben der Liste, über ihr und statt ihr. Welcher gilt, entscheidet die Breite des Fensters zusammen mit „Fenster teilen“ (`window_size.dart`). Die Liste bleibt dabei an derselben Stelle im Baum der Widgets und behält so ihre Position.
- **Wie die Liste aussieht,** hängt nur von dem Platz ab, der ihr neben dem Eintrag bleibt, nicht vom Fenster.
- **Ausgewählt und offen sind zweierlei.** Nur ein offener Eintrag darf außerhalb des Tabs liegen, etwa nach „Öffnen“ bei „Gibt es schon“. Beim Schließen geht die Auswahl dorthin zurück, wo sie war.
- **Frage vor dem ersten Link:** Ob sie schon bestätigt ist, steht in `settings` (`browser_explained`). Lässt sich das nicht speichern, öffnet die App den Link trotzdem und fragt nach dem nächsten Start noch einmal.
- **Ändern:** `ItemEditor` hält den offenen Wert und speichert ihn, `ItemActions` enthält alles, was man mit einem Eintrag tun kann, samt Hinweis unten. Schritt 6 nutzt `ItemActions` für die Zeile weiter.
- **Wann ein Feld als verlassen gilt,** entscheidet der Fokus. Ein Wechsel zu einer anderen App zählt nicht, ein Klick auf den Hinweis unten auch nicht. Zieht der Eintrag an einen anderen Platz um, weil das Fenster schmaler wird, zieht das offene Feld mit.
- **Verschwindet ein offener Wert,** etwa weil „Rückgängig“ den neuen Durchgang entfernt, schließt sich das Feld, ohne zu speichern.
- **Beim Beenden** speichert die App ein offenes Feld, bevor sie die Datenbank schließt (SPEC.md §12.1). Einen Entwurf wie bei „Neuer Titel“ gibt es dafür nicht.
- **Tasten:** Solange ein Feld offen ist, gehören Pfeile, Strg+C und Strg+V dem Feld. Strg+N und Strg+1 bis 3 wirken weiter.
- **Kommt später:** „+1“, nächster Schritt, Löschen und die Leiste nach „Fertig gesehen“ (Schritt 6).

**Abnahme:** Widget-Tests der vier Abläufe; Selbsttest deckt alle Kommandos ab.

**Danach:** frühestens jetzt die erste 0.x-Version. Bis Phase 6 speichert die App unverschlüsselt, und Export und Import als Sicherung kommen erst in Phase 5. Die frühen 0.x-Versionen sind deshalb nur für Testdaten gedacht.

**Vor der ersten 0.x-Version auf GitHub:** Tags `v*` gegen Verschieben und Löschen schützen, unveränderliche Releases (Immutable Releases) einschalten. Releases entstehen deshalb als Entwurf und werden erst veröffentlicht, wenn alle Dateien dabei sind.

### Phase 5 – Daten
JSON-Export/-Import, Einstellungen mit dem automatischen Leeren der Zwischenablage, endgültiges Entfernen, Datenübernahme aus der früheren Version (§2.5).

**Abnahme:** Roundtrip-Test grün.

### Phase 6 – Verschlüsselung & Logs
Assistent, Ein/Aus, Passwort ändern, alles neu verschlüsseln, Wiederherstellungsschlüssel, Auto-Sperre als Einstellung (Inaktivität, Bildschirmsperre mit Ruhezustand), Argon2id + Passwortempfehlung, verschlüsselte Exporte, „Sicherung einsetzen“ zusammen mit dem Fehlerbildschirm beim Start (SPEC.md §13.1), Aufnahmeschutz (Windows), Logger. Dazu im Startcode für Windows mehr sperrbarer Arbeitsspeicher und der Schutz vor Speicherauszügen (SECURITY-CONCEPT.md §4.9).

**Abnahme:** Klartext-, Log- und Roundtrip-Tests grün.

### Phase 7 – Feinschliff & v1.0
Animationen, Befehlspalette, Tastaturkürzel, Hilfe-Seite mit Grenzen, Lizenzen.

Dazu, was erst kurz vor 1.0 kommt:
- **Violette Stunde** als zweites Design zum Umschalten
- **Startseite „Heute“** als weitere Auswahl bei „Start mit“. Der Tab erscheint nur, wenn sie gewählt ist
- **Gezeichnete Cover** als Einstellung, anfangs aus. Dafür vorher neue Vorschläge zeigen, die Zeichnungen im Entwurf sind nur Platzhalter

**Update per Klick** (SPEC.md §12.2, SECURITY-CONCEPT.md §4.10):
- Suche, Download, Prüfung, Probestart, Hilfsprogramm für den Tausch
- Haupt- und Reserveschlüssel erzeugen und getrennt sichern
- Ablauf für Releases: CI baut den Entwurf, der Entwickler signiert lokal, erst dann wird veröffentlicht
- README: Tausch von Hand, und was zu tun ist, wenn dabei der Strom ausfällt
- kommt schon in eine 0.x-Version, damit der Sprung auf 1.0 darüber läuft

**Abnahme:** Release-zip (Windows) und Release-tar.gz (Linux) aus der CI. Update zwischen zwei Testversionen unter Windows (mit eingeschaltetem Defender) und Linux, auch mit Abbruch und mit manipulierter Datei.

### Später
Android → Sync → ggf. Metadaten. Die Architektur (§2.2, §2.3) ist darauf vorbereitet.

Ideen nach 1.0, noch nicht entschieden:
- Englisch und Light Mode
- weitere Designs. Lieber wenige: Jedes muss bei jeder neuen Ansicht mitgeprüft werden
- Schalter „kompakt“ für engere Zeilen
- kleines Fenster neben dem Browser (unter Linux evtl. nicht immer im Vordergrund)
- Befehle in der Schnellsuche, z. B. „unter dioden +1“
- Titel online nachschlagen über TMDB: standardmäßig aus, nur auf Knopfdruck, eigener Schlüssel des Nutzers. Bedingungen von TMDB vorher neu prüfen (Quellenangabe, begrenzte Speicherdauer). IMDb scheidet aus, weil es das Auslesen verbietet

---

## 7. Risiken

| Risiko | Auswirkung | Gegenmaßnahme |
|---|---|---|
| SQLCipher unter Linux nur als Systembibliothek | App startet auf fremden Rechnern nicht | **Im Spike ausgeräumt:** Bibliothek wird mitgeliefert, Rückfallebene nicht nötig |
| glibc-Version des Linux-Builds | läuft nicht auf älteren Distros | Release-Build auf Ubuntu 22.04 in der CI |
| GitHub schaltet Ubuntu 22.04 in der CI am 17.04.2027 ab, mit Ausfällen ab dem 23.03.2027 ([Ankündigung](https://github.com/actions/runner-images/issues/14254)) | CI unter Linux rot, kein Merge möglich | eigener Pull Request bis Mitte März 2027, voraussichtlich Ubuntu 22.04 als Container auf einem neueren System. `bwrap` und `strace` brauchen dort vermutlich zusätzliche Rechte |
| Grafiktreiber schreibt Caches nach `%LOCALAPPDATA%` | Regel „nur im App-Ordner schreiben“ nicht voll erreichbar | Im Spike bestätigt (AMD), dazu ein Registry-Eintrag mit dem Pfad der `.exe`. Als Grenze dokumentiert (SECURITY-CONCEPT.md §5.3) |
| Argon2id in reinem Dart zu langsam | Entsperren dauert mehrere Sekunden | Im Spike bestätigt (über 2 s bei 256 MiB). Deshalb natives `sodium` in eigenem Isolate |
| Virenscanner hält das Update für schädlich, weil ein unsigniertes Programm sich selbst ersetzt | Update scheitert, Fehlalarm | mit Defender testen; Tausch von Hand bleibt möglich und wird dann erklärt |
| Beide Signaturschlüssel verloren | vorhandene Installationen nehmen keine Updates aus der App mehr an | zwei Schlüssel, getrennt gesichert; Ersetzen von Hand geht weiterhin |
| Geschütztes Kopieren unter Linux wird nicht von allen Zwischenablage-Managern beachtet | Link kann im Verlauf landen | dokumentieren, automatisches Leeren als Ergänzung |

---

## 8. Noch offen (wird in späteren Phasen geklärt)

- Eigenes Symbol statt des Flutter-Symbols → vor der ersten 0.x-Version
- Kontrast: Ganz unten rechts im Fenster, wo der Lichtschein liegt, erreichen Fehler und Aktionen in der gewählten Zeile in beiden Designs nur rund 4,0 statt 4,5 : 1 → mit Schritt 6 der Phase 4, wenn man in der Zeile ändern kann
- Start: Auf dem PC vergehen unter Windows 1,9 s, bis das Fenster erscheint. 1,7 s davon liegen vor dem ersten Code der App, auch schon vor Phase 4 (gemessen am 2027-01-01, Release-Build). Die Ursache ist nicht untersucht → vor 1.0, vorher auf dem Laptop vergleichen
- Kopieren und Links öffnen auf echten Linux-Desktops, bisher nur in WSL geprüft: in virtuellen Maschinen mit Mint (X11) und mit Fedora KDE (Wayland und der Zwischenablage-Manager Klipper, der den Link nicht behalten darf). Die gemeinsame Zwischenablage mit Windows muss dabei aus sein, sonst landet der Link dort → vor 1.0
- Cloud-Zwischenablage von Windows: Ein Link aus der App darf auf einem zweiten Gerät mit demselben Microsoft-Konto nicht auftauchen, ein Text aus einem anderen Programm muss es als Gegenprobe → vor 1.0
- Aussehen des Fehlerbildschirms beim Start → zusammen mit dem Sperrbildschirm, vor Phase 6
- Beenden aus der App: `ServicesBinding.exitApplication` stürzt unter Windows beim Schließen des Fensters ab (Flutter 3.47.8, gemessen). Der Fehlerbildschirm beendet deshalb direkt den Prozess. Schließt der Nutzer das Fenster, geht es: Die App schließt vorher die Datenbank und endet ohne Fehler (unter Windows und Linux geprüft). Für das Update, das die App mit geöffneter Datenbank beendet, braucht es einen sauberen Weg → vor Phase 7
- Weitere Pakete → jedes einzeln zur Freigabe (`CLAUDE.md`, Harte Regeln). Freigegeben sind `sqlite3`, `drift` und `sodium` (SPIKE-REPORT.md §6), dazu `intl` für die App sowie `flutter_lints`, `test`, `drift_dev` und `build_runner` nur für die Entwicklung. `test` bleibt bei 1.31.1 und `build_runner` bei 2.16.1, neuere Versionen passen nicht zu Flutter 3.47.8
- Anzeige der Bewertung (0,1er / 0,5er / Sterne) → nach ersten Erfahrungen mit der App
- Ob wenige Bildvergleiche (6–8 Bilder, nur auf einem System in der CI) vor ungewollten Änderungen am Aussehen warnen → am Ende von Phase 4, vorher ändert sich das Aussehen noch in mehreren Schritten
- Ab welcher Version Updates keine Daten mehr verlieren dürfen, und ob Datenbanken veröffentlichter Versionen als Testdaten aufgehoben werden → vor der ersten 0.x-Version. Bis dahin bleibt das Format bei Nummer 1 und darf sich ohne Umstellung ändern, Testdaten können dabei unbrauchbar werden
- Update: Signaturprüfung mit `sodium`, SHA-256 und Entpacken mit den Mitteln von Dart ausprobieren. Klappt das nicht ohne neues Paket, einzeln zur Freigabe → vor Phase 7
- Laufzeit aller Tests: erst messen, dann über Abkürzungen entscheiden. Bis dahin gilt §6
