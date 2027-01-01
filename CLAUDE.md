# MovieTracker

Portabler Tracker für Filme und Serien (Flutter, Windows und Linux).

| Verbindlich für | Dokument |
|---|---|
| Verhalten und Daten | `SPEC.md` |
| Aussehen | `docs/design/DESIGN.md` |
| Schutz der Daten | `docs/SECURITY-CONCEPT.md` |
| Entscheidungen, Phasen, offene Punkte | `docs/PLAN.md` |

Projektdokumente und Pull Requests auf Deutsch, Bezeichner englisch im Code-Format. Code, Kommentare, Commits: Englisch.

## Befehle
Im Projektordner, unter Windows und Linux gleich:

| Zweck | Befehl |
|---|---|
| Pakete holen, nach dem Klonen und nach Änderungen an einer `pubspec.yaml` | `flutter pub get` |
| **Alle Prüfungen**, dieselben wie in der CI | `dart run tools/bin/check.dart` |
| nur einzelne: `generated`, `rules`, `format`, `analyze`, `core`, `tools`, `app` | `dart run tools/bin/check.dart rules app` |
| Code für die Datenbank neu erzeugen, nach jeder Änderung an `packages/core/lib/src/database/` | in `packages/core/`: `dart run build_runner build` |
| Code formatieren | `dart format app packages tools` |
| App starten, Daten liegen dann in `app/build/` | in `app/`: `flutter run -d windows` oder `-d linux` |
| unter Windows die aktuelle App bauen und öffnen, auch per Doppelklick. Daten bleiben in `.test-artifacts/dev-data/` | `tools\start.cmd` |
| neuen Ordner `.test-artifacts/sample-600/` mit 600 erfundenen Titeln füllen, unter Windows danach damit starten | `dart run packages/core/tool/sample_data.dart 600`, `tools\start.cmd sample-600` |
| App bauen | in `app/`: `flutter build windows` oder `linux` |
| App bauen, prüfen und nach `dist/` packen. Öffnet kurz einige Fenster | `dart run tools/bin/package.dart` |
| ebenso, prüft auch das geschützte Kopieren. Überschreibt die Zwischenablage und legt nur Text zurück, braucht unter Linux `xclip` | `dart run tools/bin/package.dart --clipboard` |
| Portabilitätstest mit der gepackten App. Öffnet kurz einige Fenster, fragt unter Windows einmal nach Admin-Rechten | `dart run tools/bin/portability.dart` |
| unter Windows einen Befehl in WSL ausführen, auf einer Kopie | `wsl -d Ubuntu-22.04 -- bash -l tools/wsl.sh <Befehl>` |

Was `rules` prüft, steht in `docs/PLAN.md` §6 (Phase 3). Die Liste der erlaubten Pakete in `tools/lib/rules.dart` wird nur nach Freigabe erweitert.

## Harte Regeln
Nicht verhandelbar. Abweichen nur, wenn der Nutzer es ausdrücklich entscheidet. Die Gründe stehen in den genannten Abschnitten.

### Portabilität (Desktop)
1. **Nur im App-Ordner schreiben**, und dort nur in `data/`. Nichts in Benutzer-, Temp- oder Cache-Ordner und nichts in die Registry. Was Flutter und das System von sich aus schreiben, wird nach `data/runtime/` umgeleitet (SECURITY-CONCEPT §4.2). Ausnahmen:
   - das Update: Arbeitsordner `update/` und Tausch von `app-windows/` bzw. `app-linux/` (SPEC §12.2)
   - ein Export in einen Ordner, den der Nutzer selbst eintippt (SPEC §11.2)
2. **Alle Pfade aus dem Ort der ausführbaren Datei** oder aus `--data-dir`, nie aus dem Arbeitsverzeichnis. Den Datenordner bestimmt nur der Runner (`data_dir.cpp`, `data_dir.cc`), Dart bekommt ihn von dort. Kein `path_provider`, kein `shared_preferences`.
3. **Keine Dateidialoge des Systems.** Export und Import laufen über einen eigenen Dialog.
4. **Neue Pakete nur nach Freigabe**, jedes einzeln. Vorher prüfen, ob es außerhalb des App-Ordners liest oder schreibt oder ins Netz geht.
5. **SQLite:** `temp_store = MEMORY`, `journal_mode = DELETE` (PLAN §2.7).
6. **Schriften** werden mitgeliefert.
7. **Ausgeliefert wird ein entpackter Ordner** (`zip`, `tar.gz`). Kein Installer, keine selbstentpackende Datei, kein AppImage, Flatpak oder Snap.
8. **Portabilität wird durch Tests nachgewiesen**, nicht angenommen. Was die App nicht verhindern kann, steht in SECURITY-CONCEPT §5.3.

### Datenschutz
1. **Keine Inhalte im Protokoll, auf der Konsole und in Meldungen zu unerwarteten Fehlern** (SPEC §13): keine Titel, Tags, Notizen, Links, Suchbegriffe oder Dateinamen von Exporten. Das Protokoll ist anfangs aus und nimmt nur feste Ereigniscodes an. Kein `print`, kein `debugPrint`.
2. **Kein Netzzugriff ohne ausdrückliche Zustimmung.** In 1.0 gibt es nur die Suche nach Updates und deren Download (SPEC §12.2). Keine Telemetrie, keine Absturzberichte, nichts im Hintergrund.
3. **Einstellungen, Protokoll und eigene Caches liegen in der Datenbank**, nicht in losen Dateien. `bootstrap.json` enthält nur, was zum Entsperren nötig ist (SECURITY-CONCEPT §4.1).
4. **Kopieren nur über die geschützte Funktion** `copyProtected`, nie über `Clipboard.setData`. Textfelder nur als `EntryField` (SECURITY-CONCEPT §4.3).
5. **Neutrale Namen:** Der Fenstertitel ist immer nur „MovieTracker“, Exporte heißen nach Datum und Uhrzeit.
6. **Link kopieren ist der Normalfall**, Öffnen im Browser eine bewusste Aktion.

### Code und Daten
1. **Der Kern kennt kein Flutter.** Fachlogik und Datenzugriff liegen in `packages/core`, die Oberfläche in `app/`.
2. **Schreiben nur über die Kommandos im Kern** (PLAN §2.2). Die Oberfläche greift nie direkt auf die Datenbank zu.
3. **Löschen heißt `deleted_at` setzen.** Endgültig entfernt wird nur auf ausdrücklichen Wunsch des Nutzers (SPEC §2.7).
4. **Keine Texte im Code**, nur über ARB-Dateien. **Keine Farben und anderen Werte des Designs direkt im Widget**, nur über Design-Tokens (PLAN §3.5).

## Projektstruktur
Begründung: PLAN §2.3. Alle Teile teilen sich eine `pubspec.lock` und eine `analysis_options.yaml` im Projektordner.

| Ordner | Inhalt |
|---|---|
| `packages/core/` | reines Dart: Fachlogik, Datenbank, Kommandos, Import und Export, Verschlüsselung |
| `app/` | Oberfläche in Flutter, nativer Startcode (Runner) für Windows und Linux |
| `tools/` | Skripte: Prüfung der Regeln, Packen, Portabilitätstests |
| `docs/` | Plan, Sicherheitskonzept, Design |

In der fertigen App liegt `data/` **neben** `app-windows/` und `app-linux/`. Nicht verwechseln: Flutter legt in jedem Build einen eigenen Ordner `data/` an.

## Arbeitsablauf
Ein Schritt = ein Branch = ein Pull Request.

1. **Planen, dann warten.** Vor jedem Schritt einen kurzen Plan mit offenen Fragen zeigen und erst nach klarer Freigabe beginnen. Antworten auf Fragen, eine Designwahl oder „ok“ zu einem Einzelpunkt sind keine Freigabe. Ein eindeutiger Auftrag für eine kleine Änderung ist selbst die Freigabe.
2. **Committen:** nach der Freigabe selbstständig in kleinen, sauberen Commits auf dem Arbeitsbranch. Nie auf `main`, nie an den Hooks vorbei. Fehlen die Hooks (neuer Klon), erst fragen.
3. **Vor jedem Push und Pull Request** das Ergebnis zeigen und auf „pushen“ warten. Ohne Ausnahme, auch bei reiner Doku und bei Korrekturen nach roter CI.
4. **Nie selbst mergen.**
5. **Anhalten und fragen**, mit Empfehlung und den wichtigsten Alternativen, wenn eine Anforderung unklar oder widersprüchlich ist, eine Lösung von Plan, Sicherheitskonzept oder einer früheren Entscheidung abweicht oder ein neues Paket nötig wäre (`docs/PLAN.md` §8). Details innerhalb des freigegebenen Plans selbst entscheiden und im Pull Request begründen.
6. **Bessere Lösungen vorschlagen** ist erwünscht, sie still umzusetzen nicht. Verworfene Technologien nur bei neuen Fakten erneut vorschlagen.
7. **Dokumente im selben Pull Request nachziehen:** den Status in `docs/PLAN.md`, dazu `SPEC.md`, Design oder Sicherheitskonzept, wenn sich dort etwas ändert.
8. **Ehrlich melden**, was geprüft wurde, was nicht und was fehlgeschlagen ist.

### Wann ein Pull Request fertig ist
- Die CI ist grün, einschließlich der Portabilitätstests. Lokal laufen sie auf beiden Systemen nach größeren Schritten und vor jedem Release.
- Neues Verhalten hat Tests, auch jede Umstellung des Datenbankformats. Reine Doku braucht keine.
- Die Dokumente sind nachgezogen (Punkt 7).
- Der Text nennt, was geprüft wurde und was nicht.

## Design
Für neue Ansichten und alles, was das freigegebene Design nicht abdeckt: mehrere deutlich verschiedene Vorschläge zum Ausprobieren zeigen, mit den Prüffällen aus `docs/PLAN.md` §3.1. Eine Entscheidung nach der anderen, am Ende eine Übersicht. Erst nach der Wahl bauen. Nur erfundene Titel und Links verwenden.

## Git
Gearbeitet wird auf einem Branch je Schritt, zurück nach `main` per Pull Request mit grüner CI und „Rebase and merge“ (s. `docs/PLAN.md`, Zeile „Branches“). Kein direkter Push auf `main`.

**Kürzel** vor jedem Commit und im Titel jedes Pull Requests: `feat` neue Funktion, `fix` Fehler in der App, `test` nur Tests, `docs` nur Doku, `refactor` Umbau ohne neues Verhalten, `build` Bauen und Packen, `ci` nur die CI, `chore` Rest. Dazu der Bereich `core`, `app` oder `tools`, wenn es nur einen betrifft. Commits englisch: `feat(app): add a self-test mode`, Pull Requests deutsch: `build: Packen (Phase 3, Schritt 3)`. Versionsnummern folgen `docs/PLAN.md` §1, nicht den Kürzeln.

## Privatsphäre
Keine persönlichen Daten im Repo: keine Namen, keine Benutzerpfade, keine echten E-Mail-Adressen (Commit-Autor = GitHub-noreply-Adresse). Das gilt auch für Pull-Request-Texte, Branch-Namen und Screenshots, die kein Hook prüft. Persönliche Hinweise gehören in `CLAUDE.local.md` (nicht im Repo).
