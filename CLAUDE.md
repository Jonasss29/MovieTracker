# MovieTracker

Grundlage: `docs/PLAN.md` (Entscheidungen, Phasenplan) und `docs/SECURITY-CONCEPT.md` (Sicherheitskonzept). Das ursprüngliche Briefing liegt nur lokal und ist nicht Teil des Repos.
Projektdokumente und Pull Requests auf Deutsch, Bezeichner englisch im Code-Format. Code, Kommentare, Commits: Englisch.
Diese Datei ist vorläufig und wird in Phase 2 um harte Regeln, Befehle und Projektstruktur ergänzt.

## Arbeitsablauf
Ein Schritt = ein Branch = ein Pull Request.

1. **Planen, dann warten.** Vor jedem Schritt einen kurzen Plan mit offenen Fragen zeigen und erst nach klarer Freigabe beginnen. Antworten auf Fragen, eine Designwahl oder „ok“ zu einem Einzelpunkt sind keine Freigabe. Ein eindeutiger Auftrag für eine kleine Änderung ist selbst die Freigabe.
2. **Committen:** nach der Freigabe selbstständig in kleinen, sauberen Commits auf dem Arbeitsbranch. Nie auf `main`, nie an den Hooks vorbei. Fehlen die Hooks (neuer Klon), erst fragen.
3. **Vor jedem Push und Pull Request** das Ergebnis zeigen und auf „pushen“ warten. Ohne Ausnahme, auch bei reiner Doku und bei Korrekturen nach roter CI.
4. **Nie selbst mergen.**
5. **Anhalten und fragen**, mit Empfehlung und den wichtigsten Alternativen, wenn eine Anforderung unklar oder widersprüchlich ist, eine Lösung von Plan, Sicherheitskonzept oder einer früheren Entscheidung abweicht oder ein neues Paket nötig wäre (`docs/PLAN.md` §8). Details innerhalb des freigegebenen Plans selbst entscheiden und im Pull Request begründen.
6. **Bessere Lösungen vorschlagen** ist erwünscht, sie still umzusetzen nicht. Verworfene Technologien nur bei neuen Fakten erneut vorschlagen.
7. **Status in `docs/PLAN.md`** im selben Pull Request nachziehen.
8. **Ehrlich melden**, was geprüft wurde, was nicht und was fehlgeschlagen ist.

## Design
Für neue Ansichten und alles, was das freigegebene Design nicht abdeckt: mehrere deutlich verschiedene Vorschläge zum Ausprobieren zeigen, mit den Prüffällen aus `docs/PLAN.md` §3.1. Eine Entscheidung nach der anderen, am Ende eine Übersicht. Erst nach der Wahl bauen. Nur erfundene Titel und Links verwenden.

## Git
Gearbeitet wird auf einem Branch je Schritt, zurück nach `main` per Pull Request mit grüner CI und „Rebase and merge“ (s. `docs/PLAN.md`, Zeile „Branches“). Kein direkter Push auf `main`.

## Privatsphäre
Keine persönlichen Daten im Repo: keine Namen, keine Benutzerpfade, keine echten E-Mail-Adressen (Commit-Autor = GitHub-noreply-Adresse). Das gilt auch für Pull-Request-Texte, Branch-Namen und Screenshots, die kein Hook prüft. Persönliche Hinweise gehören in `CLAUDE.local.md` (nicht im Repo).
