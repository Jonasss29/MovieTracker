# MovieTracker – Spezifikation

> Stand: 2026-12-29 · Beschreibt Version 1.0. Was wann gebaut wird, steht in [docs/PLAN.md](docs/PLAN.md) §6.

## 1. Überblick

### 1.1 Was wo steht

| Frage | Dokument |
|---|---|
| Wie verhält sich die App? Welche Daten speichert sie? | **dieses Dokument, verbindlich** |
| Wie sieht sie aus? Farben, Maße, Fensterstufen, Bewegung | [docs/design/DESIGN.md](docs/design/DESIGN.md) |
| Wie sind die Daten geschützt? Verfahren, Restrisiken | [docs/SECURITY-CONCEPT.md](docs/SECURITY-CONCEPT.md) |
| Warum so, und in welcher Reihenfolge? | [docs/PLAN.md](docs/PLAN.md) |

Der Entwurf in `docs/design/prototype/` dient nur zum Nachsehen. Wo er abweicht, gilt dieses Dokument.

Einstellungen, Einrichtung beim ersten Start, Sperrbildschirm sowie Export und Import sind hier nur im Verhalten beschrieben. Ihre Entwürfe entstehen vor Phase 5 und 6. Texte in Anführungszeichen sind Vorschläge, wenn es dazu noch keinen Entwurf gibt.

### 1.2 Begriffe

| In der App | Im Code | Bedeutung |
|---|---|---|
| Eintrag | `media_item` | ein Film oder eine Serie |
| Stand | `season`, `episode` | „S1 F9“ heißt: Folge 9 ist die aktuelle oder nächste, nicht die zuletzt gesehene |
| Position | `position_seconds` | Stelle im Film oder in der aktuellen Folge |
| Note | `rating_tenths` | Bewertung von 0 bis 10 |
| Notiz | `note` | eine Zeile, steht auch in der Liste |
| Sonstiges | `details` | beliebig lang, steht nur im Eintrag |
| Termin | `release_date` | wann ein Titel oder neue Folgen erscheinen |
| Durchgang | `viewing` | einmal ganz gesehen |

| Status in der App | Im Code | Gilt für |
|---|---|---|
| Schaue ich | `watching` | beide |
| Merkliste | `watchlist` | beide |
| Wartet auf Folgen | `awaiting_episodes` | nur Serien: alles Erschienene gesehen |
| Pausiert | `paused` | beide |
| Gesehen | `watched` | beide |
| Abgebrochen | `dropped` | beide |

### 1.3 Grundregeln

- **Jede Änderung ist sofort gespeichert.** Es gibt keinen Speichern-Knopf, außer im Fenster „Neuer Titel“.
- **Jede Änderung an Einträgen und Tags lässt sich rückgängig machen** (§7).
- **Kein stiller Fehler.** Was die App nicht annimmt, sagt sie an der Stelle, an der es passiert, mit einem Beispiel für eine richtige Eingabe.
- **Alles geht ohne Maus** (§8).
- **Die App schreibt nur in ihren eigenen Ordner und geht nie von selbst ins Netz.** Einzige Ausnahme ist ein Export, für den der Nutzer selbst einen anderen Ordner eintippt (§11.2). Ins Netz geht sie nur, um nach einem Update zu suchen und es zu laden, jeweils nach Zustimmung (§12.2). Was sie nicht verhindern kann, steht in SECURITY-CONCEPT.md §5.3.

---

## 2. Daten

### 2.1 Eintrag

Pflicht sind nur Titel, Typ und Status. Leer heißt immer „nicht bekannt“ und wird als `NULL` gespeichert, nie als 0 oder leerer Text.

| Feld | Erlaubt | Hinweis |
|---|---|---|
| `id` | UUID v4 | |
| `type` | `movie`, `series` | |
| `title` | 1 bis 300 Zeichen | Leerraum am Rand fällt weg, mehrfacher wird zu einem Leerzeichen |
| `year` | 1880 bis aktuelles Jahr + 10 | Film: Erscheinungsjahr, Serie: Startjahr |
| `status` | s. §1.2 | |
| `status_changed_at` | Zeitpunkt | ändert sich nur mit dem Status |
| `season`, `episode` | 1 bis 9999 | nur bei Serien, immer beide oder keines |
| `position_seconds` | 0 bis 359.999 (99:59:59) | |
| `rating_tenths` | 0 bis 100 | leer = keine Note, 0 ist eine echte Note |
| `favorite` | ja, nein | |
| `note` | eine Zeile, bis 500 Zeichen | eingefügte Umbrüche werden zu Leerzeichen |
| `details` | bis 20.000 Zeichen | Umbrüche bleiben erhalten |
| `link` | `http://` oder `https://`, bis 4.096 Zeichen | höchstens einer je Eintrag |
| `last_watched_on` | Datum ab 1880, nicht in der Zukunft | |
| `release_date` | `JJJJ-MM` oder `JJJJ-MM-TT`, Jahr wie bei `year` | die Form sagt, ob der Tag bekannt ist |
| `release_hint_hidden` | ja, nein | Hinweis „neu erschienen“ ausgeblendet |
| `created_at`, `updated_at`, `deleted_at` | Zeitpunkt | |

Zeitpunkte stehen in UTC. Datumsangaben ohne Uhrzeit meinen den Tag am Ort des Nutzers. Den Tageswechsel bemerkt die App auch, während sie läuft.

`updated_at` ändert sich bei jeder Änderung am Eintrag, an seinen Durchgängen und seinen Tags. Wird ein Tag umbenannt, ändert das die Einträge nicht.

### 2.2 Was der Status mit den Feldern macht

| Neuer Status | Wirkung |
|---|---|
| Schaue ich | `last_watched_on` = heute, Termin wird geleert. Eine Serie ohne Stand beginnt bei S1 F1 |
| Merkliste | Stand und Position bleiben erhalten |
| Wartet auf Folgen | Position wird geleert |
| Pausiert, Abgebrochen | Termin wird geleert, Stand und Position bleiben |
| Gesehen | neuer Durchgang mit dem Datum von heute, Position und Termin werden geleert |

- Einen Termin haben nur Einträge mit „Merkliste“ und „Wartet auf Folgen“.
- Bei „Gesehen“ ist `last_watched_on` immer das Datum des letzten Durchgangs und nicht einzeln änderbar. Verlässt der Eintrag „Gesehen“, bleiben die Durchgänge.
- Ändert sich Staffel, Folge oder Position, wird `last_watched_on` heute. Ausgenommen sind eine Folge zurück sowie Einträge mit „Merkliste“ und „Gesehen“: Bei „Gesehen“ berichtigt eine neue Zahl nur den Stand.
- Hat eine Serie noch keinen Stand und trägt der Nutzer nur die Staffel oder nur die Folge ein, ist das andere 1.
- Die Position gehört zur Folge. Ändert sich Staffel oder Folge, wird sie geleert. Bei „Gesehen“ und „Wartet auf Folgen“ gibt es keine.
- **Typ ändern:** Wird aus einer Serie ein Film, fallen Staffel und Folge weg. Aus „Wartet auf Folgen“ wird „Schaue ich“.

### 2.3 Durchgänge

`viewings`: `id`, `media_id`, `completed_on` (Datum oder leer), `created_at`, `updated_at`, `deleted_at`.

Durchgänge lassen sich bei jedem Status nachtragen, ändern und entfernen. Ein neuer steht zuerst auf heute, das Feld für das Datum ist gleich offen. „Ohne Datum“ ist möglich, ein Datum in der Zukunft nicht. Außerhalb von „Gesehen“ ändert ein nachgetragener Durchgang `last_watched_on` nicht. Bleibt bei „Gesehen“ kein Durchgang übrig, ändert sich der Status nicht, und `last_watched_on` ist leer.

### 2.4 Tags

`tags`: `id`, `name`, `created_at`, `updated_at`, `deleted_at`. `media_tags`: `media_id`, `tag_id` und dieselben drei Zeitpunkte.

- 1 bis 50 Zeichen, ohne Leerraum am Rand und ohne `#` am Anfang. Mehrfacher Leerraum wird zu einem Leerzeichen.
- Groß- und Kleinschreibung unterscheidet keine Tags, auch nicht bei Umlauten. Die zuerst benutzte Schreibweise bleibt.
- Tags, die kein Eintrag mehr hat, tauchen nur noch in der Tag-Verwaltung auf (§9.3).

### 2.5 Was die Eingabefelder verstehen

| Feld | Verstanden | Nicht verstanden |
|---|---|---|
| Position | `1:23:45`, `47:10` (Minuten und Sekunden, auch `90:00`), leer | `47`, `1:75:00` |
| Note | `8`, `8,5`, `8.5`, leer. Mehr als eine Nachkommastelle wird gerundet | `11`, `gut` |
| Jahr | vierstellig, leer | `87` |
| Staffel, Folge | ganze Zahl ab 1 | `0`, `1.5` |
| Link | `http://…` und `https://…` mit Rechnernamen | `stream.example`, `javascript:…` |
| Termin | s. unten | Jahr allein: „Der Monat fehlt noch, zum Beispiel 3/2027.“ |
| Gesehen am | s. unten, leer = unbekannt | Monat oder Jahr allein, ein Tag in der Zukunft oder vor 1880 |

**Termin** (angenommen, heute ist der 29.12.2026):

| Eingabe | Bedeutung |
|---|---|
| `3`, `März`, `mrz` | März 2027 |
| `3/27`, `3.2027`, `3 27`, `0327`, `2027-03`, `März 27` | März 2027 |
| `14.3.`, `14/3`, `14 3`, `1403`, `14. März` | 14.03.2027 |
| `14.3.27`, `14 3 2027`, `140327`, `2027-03-14` | 14.03.2027 |
| `vorgestern`, `gestern`, `heute`, `morgen`, `übermorgen` | dieser Tag |

Fehlt das Jahr, ist das nächste mögliche gemeint. Zwei Zahlen sind Tag und Monat, wenn die zweite höchstens 12 ist, sonst Monat und Jahr.

**Gesehen am** versteht dieselben Formen mit Tag. Fehlt das Jahr, ist der letzte solche Tag gemeint, aber nur innerhalb der letzten zwölf Monate: Am 29.12.2026 ist `28.12.` gestern und `30.12.` ein Tag im Jahr 2025. Liegt der Tag länger zurück, etwa `29.2.`, verlangt das Feld das Jahr.

**Für beide gilt:**
- Punkt, Leerzeichen, Schrägstrich und Bindestrich trennen gleich gut, auch wenn das Jahr vorn steht (`2027 03 14`). Ganz ohne Trennzeichen sind es genau 4, 6 oder 8 Ziffern, mit Tag und Monat in je zwei Ziffern.
- Bei den Monaten gehen auch `Jänner` und `Feber`.
- Ein Jahr mit zwei Ziffern gehört in die 2000er, solange es höchstens zehn Jahre voraus liegt, sonst in die 1900er: 2026 ist `3/36` März 2036 und `28.12.99` der 28.12.1999. Vier Ziffern gelten genau so, wie sie dastehen.
- Unter dem Feld steht beim Tippen, was die App verstanden hat, auch dass ein Tag bei „Gesehen am“ noch in der Zukunft liegt. Solange sie nichts versteht, stehen dort Beispiele, die zum heutigen Datum passen.
- Gemeint bleibt der Tag, den die App beim Tippen angezeigt hat, auch nach Mitternacht oder in einem Entwurf (§5). Öffnet sich ein Entwurf erst am nächsten Tag wieder, steht statt `gestern` das volle Datum da.
- Gibt es einen Tag nicht, etwa `31.4.`, sagt der Grund genau das. Bei einem Jahr allein nennt er auf der Merkliste das Feld „Jahr“.
- ↑ und ↓ gehen um einen Monat oder, bei bekanntem Tag, um einen Tag weiter, bei „Gesehen am“ höchstens bis heute. Von einem Tag in der Zukunft führen sie dort zu heute.

**Staffel und Folge** haben − und +, ↑ und ↓ tun dasselbe. Wer so zu einer anderen Staffel geht, beginnt dort bei Folge 1.

**Jahr im Titel:** Aus „Salzgrenze (1987)“ werden Titel und Jahr, wenn noch kein anderes Jahr eingetragen ist. Bei „Salzgrenze 1987“ fragt das Fenster „Neuer Titel“ nach, weil die Zahl zum Titel gehören kann.

**Falsche Eingabe:** Beim Tippen ist nie etwas falsch, weil noch etwas fehlen kann. In einem Eintrag gilt: Nach Enter bleibt das Feld mit dem Text offen, darunter steht der Grund. Verlässt man das Feld auf andere Weise, gilt wieder der alte Wert, und ein Hinweis unten nennt den Grund. Für „Neuer Titel“ gilt §5.

### 2.6 Erschienen oder nicht

Abgeleitet, nie als Status gespeichert. Gilt nur für „Merkliste“ und „Wartet auf Folgen“.

| Bekannt | Noch nicht erschienen | Erschienen |
|---|---|---|
| Tag | vor diesem Tag | ab diesem Tag |
| nur Monat | bis der Monat vorbei ist | ab dem Ersten des nächsten Monats |
| nur ein künftiges Jahr, ohne Termin | bis das Jahr beginnt (nur „Merkliste“) | ab dem 1. Januar, ohne Hinweis „neu“ |

- **Neu erschienen** ist ein Eintrag, dessen Termin vergangen ist. Das endet, wenn der Nutzer anfängt zu schauen oder den Hinweis ausblendet. Wer einen Termin einträgt, der schon vorbei ist, bekommt keinen Hinweis.
- **Jahr aus dem Termin:** Auf der Merkliste füllt der Termin ein leeres Jahr. Verschiebt sich der Termin, wandert das Jahr mit, solange niemand ein anderes eingetragen hat. Bei „Wartet auf Folgen“ bleibt das Startjahr der Serie unberührt.
- **Worauf eine Serie wartet**, ergibt sich aus dem Stand: S4 F1 heißt „Staffel 4“, S4 F6 heißt „Staffel 4, Folge 6“.

### 2.7 Löschen in den Daten

Gelöschtes bleibt in der Datenbank und bekommt nur `deleted_at`. So lässt es sich zurückholen, und ein späterer Abgleich zwischen Geräten weiß davon. Das gilt auch für Durchgänge, Tags und deren Zuordnung.

**Endgültig entfernen** gibt es nur auf ausdrücklichen Wunsch (§9.3). Danach stehen nur noch `id` und `deleted_at` in der Datenbank, in einer eigenen Tabelle `removed_records`. Titel, Links und alles andere dürfen auch in freien Bereichen der Datei nicht mehr zu finden sein.

---

## 3. Hauptfenster

Aufbau, Fensterstufen und die Regeln für Tabs, Fokus und Klickflächen: [DESIGN.md](docs/design/DESIGN.md) §2 und §3.

### 3.1 Kopfzeile

| Element | Verhalten |
|---|---|
| Suchfeld | öffnet die Schnellsuche (§6) |
| Beides · Filme · Serien | gilt für die Liste und alle Tabs samt ihren Zahlen. Bei „Filme“ entfällt der Tab „Wartet auf Folgen“. War er offen, kommt „Schaue ich“ |
| Tag-Filter | alle Tags oder genau einer |
| Nur Favoriten | an, aus |
| Fenster teilen | Seitenleiste bleibt stehen und folgt der Auswahl. Die Wahl wird je Fensterstufe gespeichert. Ist das Fenster dafür zu schmal, fehlt der Knopf ([DESIGN.md](docs/design/DESIGN.md) §3) |
| Neu | öffnet „Neuer Titel“ (§5) |
| Menü | „Sperren“ (nur mit Passwortschutz), „Einstellungen“ |

Die Filter wirken zusammen und bleiben beim Tabwechsel bestehen. Beim Start und nach dem Entsperren steht der Schalter auf „Beides“, und beide Filter sind aus. So scheint nie etwas zu fehlen.

### 3.2 Tabs

| Tab | Zeigt | Sortiert nach | Spalten im breiten Fenster |
|---|---|---|---|
| Alle | alles | zuletzt geändert | Jahr, Status, Stand, Note, Geändert |
| Schaue ich | `watching` | zuletzt gesehen | Jahr, Stand, Zuletzt gesehen |
| Merkliste | `watchlist` | zuletzt gemerkt | Jahr, Tags, Gemerkt |
| Demnächst | s. §3.5 | Termin | s. §3.5 |
| Wartet auf Folgen | `awaiting_episodes` | Termin | Jahr, Wartet auf, Termin, Note |
| Pausiert | `paused` | Beginn der Pause | Jahr, Stand, Pausiert |
| Gesehen | `watched` | zuletzt gesehen | Jahr, Note, Gesehen am |
| Abgebrochen | `dropped` | zuletzt gesehen | Jahr, Stand, Note, Zuletzt gesehen |

- Im mittleren Fenster steht das Jahr beim Titel, und „Geändert“ entfällt. Im schmalen Fenster stehen alle Angaben unter dem Titel.
- Jeder Tab zeigt seine Anzahl nach Schalter und Filtern. Bei „Demnächst“ zählen nur Einträge mit künftigem Termin, neu Erschienenes steht daneben als „2 neu“.
- Die App startet mit dem Tab aus der Einstellung „Start mit“ (§9.1).

### 3.3 Sortierung

- Sortieren per Klick auf den Spaltenkopf, im schmalen Fenster über eine Auswahlliste: Titel, Jahr, Note, Zuletzt gesehen, Zuletzt geändert, Status seit, Termin.
- Titel laufen von A bis Z, Umlaute wie der Grundbuchstabe. Termine: der nächste zuerst. Alles andere: das Neueste oder Höchste zuerst. Leere Werte stehen immer am Ende, bei Gleichstand entscheidet der Titel.
- Ein Klick auf die aktive Spalte stellt die Sortierung des Tabs wieder her.
- Auswahl, Sortierung und Position merkt sich jeder Tab bis zum Beenden oder Sperren.
- **Neu geordnet** wird bei Tabwechsel, Schalter, Filter, Suche und Sortierung, nie durch eine Änderung an einem Eintrag. Ein neuer Eintrag steht bis dahin ganz oben.
- Nach Schalter, Filter und Sortierung beginnt die Liste wieder oben, und der erste Eintrag ist gewählt.
- Verlässt ein Eintrag den Tab, z. B. nach „Fertig gesehen“, geht die Auswahl zum nächsten. Bei offener Seitenleiste bleibt sie stehen, damit man weiterarbeiten kann.

### 3.4 Zeile

- Klick oder Enter öffnet den Eintrag. Nach Enter gelten die Tasten dort, nach einem Klick weiter in der Liste. Im schmalen Fenster gelten sie immer im Eintrag.
- Position, Jahr und Termin lassen sich in der Zeile ändern. In „Alle“ auch der Status.
- Knöpfe: „+1“ (Serien mit Stand bei „Schaue ich“, „Pausiert“ und „Wartet auf Folgen“), der nächste Schritt (§4.3) und „Link kopieren“, wenn es einen gibt.
- Ein Link ist in der Liste nie zu lesen, auch nicht als Tooltip.
- **Merkliste:** Noch nicht Erschienenes steht oben in einem eigenen Abschnitt „Noch nicht erschienen“. Er ist anfangs eingeklappt und nennt dann, was als Nächstes kommt. Zuerst Einträge mit Termin, danach die mit künftigem Jahr.

### 3.5 Tab „Demnächst“

| Abschnitt | Inhalt |
|---|---|
| Neu erschienen | das Neueste zuerst. Knöpfe: „Anfangen“ oder „Weiterschauen“ und „Ausblenden“ |
| je Monat | nach Termin. Im selben Monat stehen Einträge ohne Tag zuletzt, mit „Tag offen“ |
| Wartet, ohne Termin | Serien mit „Wartet auf Folgen“ ohne Termin, eingeklappt |

- Einträge, von denen nur ein künftiges Jahr bekannt ist, stehen nicht hier, sondern nur in der Merkliste.
- Hinweise auf Erschienenes gibt es nur in der App, nie als Benachrichtigung des Systems.

### 3.6 Leere Ansichten

| Fall | Anzeige |
|---|---|
| noch kein Eintrag | kurzer Satz und Knopf „Ersten Titel merken“ |
| Tab leer | was hier stehen würde |
| Filter oder Suche ohne Treffer | alles, was gerade wirkt, auch „Filme“ oder „Serien“. Ein Knopf hebt alles zusammen auf |

---

## 4. Eintrag

### 4.1 Lesen und ändern

Der Eintrag liest sich wie eine Seite. Ein Klick auf einen Wert öffnet an derselben Stelle das passende Feld. Es ist immer nur ein Wert offen. Staffel, Folge und Position öffnen sich zusammen: Die Tab-Taste geht von Feld zu Feld, und gespeichert wird beim Verlassen der Gruppe, als eine Änderung.

| Taste oder Klick | Wirkung |
|---|---|
| Enter | übernimmt und schließt das Feld. In „Sonstiges“ macht Enter einen Umbruch, dort übernimmt Strg+Enter |
| Klick daneben, Tab-Taste | übernimmt und schließt |
| Esc | verwirft die Änderung |

- **Falsche Eingabe:** Nach Enter bleibt das Feld offen und nennt den Grund. Verlässt man es anders, gilt wieder der alte Wert, und der Hinweis unten nennt den Grund.
- **Status und Typ** haben kein Feld, der Klick zeigt gleich die Auswahl.
- **Leere Werte** stehen als „Hinzufügen“, „Termin eintragen“ oder ähnlich da. Ein geleertes Feld entfernt den Wert. Ausgenommen sind der Titel sowie Staffel und Folge: Sind sie einmal bekannt, lassen sie sich nur ersetzen.
- **Ein neuer Durchgang** und das Datum, das man gleich danach einträgt, sind eine Änderung.

Von oben nach unten:

1. Typ, Jahr, Favorit, Löschen, Schließen
2. Titel
3. Hinweis, falls neu erschienen, mit „Ausblenden“
4. Kasten mit Stand und Position, „Staffel +1“ und „Folge +1“, darunter der Link mit „Kopieren“, „Einfügen“ und „Öffnen“
5. nächster Schritt (§4.3)
6. Notiz, Status, Termin, Note, Tags, Zuletzt, Durchgänge, Typ, Sonstiges
7. seit wann der Status gilt

„Termin“ und „Zuletzt“ erscheinen nur bei den Status, für die sie gelten (§2.2), „Zuletzt“ in der Merkliste nur, wenn schon ein Datum da ist. Vom Link steht nur die Domain da, die ganze Adresse erst beim Ändern oder unter dem Zeiger.

**Schließen:** das X, Esc, ein anderer Tab, ein Filter oder eine andere Sortierung. Ist das Fenster geteilt, bleibt der Eintrag dabei stehen: Nur das X schaltet „Fenster teilen“ aus, und Esc führt zurück in die Liste.

**Tags:** tippen und auswählen. Enter nimmt den ersten Vorschlag oder legt den Tag neu an, wenn keiner passt. Das Feld bleibt dabei für den nächsten offen. Steht beim Verlassen noch ein Name darin, wird er auch ein Tag.

### 4.2 Stand ändern

| Aktion | Wirkung |
|---|---|
| Folge +1 | nächste Folge |
| Staffel +1 | nächste Staffel, Folge 1 |
| eine Folge zurück | höchstens bis Folge 1 |
| Zahl eintippen | Staffel, Folge oder Position direkt setzen |

„+1“ ändert den Status nicht. Ist bei „Wartet auf Folgen“ der Termin schon vorbei, wird er dabei geleert.

### 4.3 Nächster Schritt

Ein Knopf im Eintrag und in der Zeile, dazu Strg+Enter:

| Status | Knopf | Danach |
|---|---|---|
| Merkliste | Anfangen | Schaue ich |
| Schaue ich | Fertig gesehen | Gesehen (§4.4) |
| Pausiert, Wartet auf Folgen | Weiterschauen | Schaue ich |
| Abgebrochen | Doch weiter | Schaue ich |
| Gesehen | Noch mal schauen | Schaue ich, Position leer, Serie wieder bei S1 F1 |

### 4.4 Fertig gesehen

Der Eintrag ist sofort „Gesehen“, mit einem Durchgang von heute. Eine Leiste unten bietet an, was freiwillig ist: Datum ändern, Note eintragen, bei Serien „Es kommen noch Folgen“. „Passt“ oder Esc schließt sie. „Rückgängig“ und Strg+Z nehmen den Abschluss und alles, was in der Leiste geändert wurde, auf einmal zurück. Dasselbe gilt, wenn man den Status von Hand auf „Gesehen“ stellt.

**„Es kommen noch Folgen“** ersetzt „Gesehen“ durch „Wartet auf Folgen“, ohne Durchgang. Vorgeschlagen wird die nächste Staffel (ohne Stand Staffel 2), wählbar ist auch die nächste Folge derselben Staffel. Der Termin kann gleich eingetragen werden. Eine schon eingetippte Note bleibt.

### 4.5 Links

| Aktion | Verhalten |
|---|---|
| Kopieren | geschützt, der Link erscheint nicht im Verlauf der Zwischenablage ([SECURITY-CONCEPT.md](docs/SECURITY-CONCEPT.md) §4.3). Der Hinweis unten nennt den Titel: „‚Salzgrenze‘: Link kopiert“. Ohne Link: „Kein Link gespeichert.“ |
| Einfügen | ersetzt den Link ohne Rückfrage durch den aus der Zwischenablage. Der Hinweis unten nennt Titel und Domain und bietet „Rückgängig“ an. Ist dort keiner: „In der Zwischenablage ist kein Link.“ Ist es derselbe, ändert sich nichts, und der Hinweis sagt das |
| Öffnen | im Standardbrowser. Beim ersten Mal fragt die App vorher im Kasten des Eintrags „Im Browser öffnen?“ und erklärt Verlauf, Browser-Konto und den Weg ohne Verlauf. „Öffnen“ bestätigt das für immer. „Abbrechen“, Esc, ein anderer Eintrag oder das Kopieren und Einfügen eines Links beenden die Frage, und sie kommt beim nächsten Mal wieder |

- Die App liest die Zwischenablage nur, wenn der Nutzer einfügt.
- **Jedes Kopieren aus der App ist geschützt**, auch markierter Text aus einem Feld. Ausschneiden entfernt den Text nur, wenn er auch kopiert wurde.
- **Neue Folge, neuer Link:** Nach „+1“ bietet der Hinweis unten „Neuen Link einfügen“ an, aber nur bei Einträgen, die schon einen Link haben. Umgekehrt bietet er nach einem neuen Link „Auch Folge +1“ an. Beides gilt dem Eintrag im Hinweis, auch wenn inzwischen ein anderer gewählt ist.

### 4.6 Löschen

Die Rückfrage an derselben Stelle beschreibt [DESIGN.md](docs/design/DESIGN.md) §3. Ist kein Eintrag offen, steht die Frage unten im Hinweis und nennt den Titel. Danach geht die Auswahl zum nächsten Eintrag, und der Hinweis bietet „Rückgängig“ an.

---

## 5. Neuer Titel

Ein Fenster, das über „Neu“, Strg+N oder die Schnellsuche aufgeht. Ein Titel genügt.

**Vorbelegt:** Status „Merkliste“. Typ „Film“, bei Schalter „Serien“ stattdessen „Serie“.

**Immer da:** Titel, Jahr, Typ, Status, Favorit, Link, Tags, Notiz, Sonstiges. Dazu je Status:

| Status | Weitere Felder |
|---|---|
| Merkliste | Erscheint |
| Schaue ich, Pausiert | Staffel und Folge (Serie), Position |
| Wartet auf Folgen | Staffel und Folge, Note, Geht weiter (Termin) |
| Gesehen | Gesehen am (heute, leer = unbekannt), Note |
| Abgebrochen | Staffel und Folge (Serie), Position, Note |

- Staffel und Folge beginnen bei 1. Gespeichert wird nur, was das Fenster beim gewählten Status zeigt. Wer den Status wieder zurückstellt, findet seine Eingaben noch vor.
- Passt der Status nicht zum neuen Typ, gilt dasselbe wie beim Eintrag (§2.2).
- Bei „Schaue ich“, „Pausiert“ und „Abgebrochen“ ist `last_watched_on` heute.
- **Gibt es schon:** Bei gleichem Titel und gleichem oder fehlendem Jahr nennt das Fenster den vorhandenen Eintrag, mit „Öffnen“. Das zeigt ihn auch dann, wenn er nicht im aktuellen Tab liegt, und die Eingaben lassen sich zurückholen wie nach „Abbrechen“. Speichern bleibt möglich. Ein anderes Jahr ist ein anderer Titel.
- **Link:** „Einfügen“ neben dem Feld trägt den Link aus der Zwischenablage ein. Ist dort keiner, bleibt das Feld, wie es ist.
- **Speichern:** Enter oder Knopf. Strg+Enter speichert und lässt das Fenster für den nächsten Titel offen, Typ und Status bleiben. Auch ein Tag (§4.1), der im Feld steht, aber noch nicht bestätigt ist, wird gespeichert.
- **Danach** bleibt der Tab derselbe. Zeigt er den neuen Eintrag, ist dieser ausgewählt, und der Hinweis unten nennt immer, wo er liegt: „‚Salzgrenze‘ gespeichert unter ‚Merkliste‘“.
- **Fehler:** Verlässt man ein Feld mit einer falschen Eingabe, wird es markiert und nennt den Grund. Der nächste Buchstabe darin hebt das auf. Ein leerer Titel gilt erst beim Speichern als Fehler. Dann sind alle falschen Felder markiert, und das erste bekommt den Fokus. Wer nur zu einer anderen App wechselt, bekommt nichts markiert.
- **Abbrechen:** Esc, „Abbrechen“ oder ein Klick daneben schließen das Fenster. War etwas ausgefüllt, bietet der Hinweis unten „Zurückholen“ an.
- **Unterbrochen:** Wird die App gesperrt oder beendet, während das Fenster ausgefüllt ist, hebt sie den Entwurf in der Datenbank auf. Nach dem Entsperren oder beim nächsten Start ist das Fenster wieder offen. Damit der Entwurf auch ein Herunterfahren und die meisten Abstürze übersteht, sichert ihn die App schon, sobald ihr Fenster den Fokus verliert. Gespeichert oder verworfen wird der Entwurf sofort gelöscht.

---

## 6. Schnellsuche

Strg+K öffnet sie von überall.

- **Leer:** „Weiterschauen“ mit den fünf zuletzt gesehenen und „Neu auf der Merkliste“ mit den vier neuesten Einträgen.
- **Durchsucht** werden Titel mit Jahr, Tags, Notiz und Sonstiges, aber keine Links. Groß- und Kleinschreibung, Umlaute und Akzente spielen keine Rolle: `marchen` findet „Märchen“, `strasse` findet „Straße“.
- **`#`** filtert nach Tag, Status oder Typ, jeweils ab dem ersten Buchstaben: `#krimi`, `#pausiert`, `#serie`. Mehrere wirken zusammen.
- **Reihenfolge:** Titel beginnt mit dem Gesuchten, ein Wort darin beginnt damit, es steht irgendwo im Titel, es steht in einem anderen Feld. Bei gleich guten Treffern kommt zuerst der Typ aus dem Schalter, dann das zuletzt Geänderte. Die Filter der Liste gelten hier nicht.
- **Darunter:** „Alle 12 Treffer in der Tabelle zeigen“ sowie „… als Film eintragen“ und „… als Serie eintragen“. Das Eintragen öffnet „Neuer Titel“ mit Titel, Jahr und Typ.

| Taste | Wirkung |
|---|---|
| ↑ ↓ | Treffer wählen |
| Enter | Link kopieren. Ohne Link den Eintrag öffnen |
| Strg+Enter | Eintrag öffnen |
| Alt+↑ | Folge +1, die Suche bleibt offen |
| Strg+V | ist etwas eingetippt und liegt ein Link in der Zwischenablage, bekommt ihn der gewählte Treffer. Sonst normales Einfügen |
| Esc | schließen |

**Treffer in der Tabelle:** wechselt zu „Alle“ und „Beides“ ohne Filter. Darüber steht „Treffer für …“ mit „Suche aufheben“, das zum vorigen Tab zurückführt.

---

## 7. Hinweise und Rückgängig

- Nach jeder Änderung steht unten für 6 Sekunden, was passiert ist, mit „Rückgängig“. Es ist immer nur ein Hinweis zu sehen. Solange der Zeiger darauf steht oder der Fokus darin liegt, bleibt er.
- Ließ sich etwas nicht speichern, nennt der Hinweis den Grund, bietet „Erneut versuchen“ an und bleibt stehen, bis man ihn schließt oder ein anderer kommt.
- Strg+Z nimmt bis zu 200 Änderungen nacheinander zurück, auch wenn der Hinweis schon weg ist. In einem Textfeld wirkt Strg+Z auf den Text.
- Was zusammengehört, wird zusammen zurückgenommen, z. B. ein Statuswechsel samt Durchgang.
- Rückgängig ist selbst eine Änderung und bekommt ein neues `updated_at`.
- Die Liste der Änderungen lebt nur im Arbeitsspeicher. Beim Sperren und Beenden ist sie weg.
- Nicht rückgängig machen lassen sich Einstellungen, Import, endgültiges Entfernen und alles rund um den Passwortschutz. Diese Aktionen fragen vorher oder legen eine Sicherung an.

---

## 8. Tasten

| Taste | Wirkung |
|---|---|
| Strg+K | Schnellsuche |
| Strg+N | Neuer Titel |
| ↑ ↓ | Eintrag wählen. Eine offene Seitenleiste folgt |
| Bild↑, Bild↓, Pos1, Ende | ebenso, aber eine Seite weiter oder bis zum Anfang oder Ende. Im Eintrag blättern Bild↑ und Bild↓ durch diesen |
| ← → | Tab wechseln, außer der Eintrag füllt das Fenster |
| Enter | Eintrag öffnen und dorthin wechseln |
| Strg+Enter | nächster Schritt (§4.3). In „Neuer Titel“: speichern und nächster |
| Alt+↑, Alt+↓ | Folge vor, Folge zurück |
| Ziffer | beginnt, die Position des gewählten Eintrags zu ändern. In „Demnächst“ und „Wartet auf Folgen“ den Termin |
| Strg+C | Link des gewählten Eintrags kopieren. Ist Text markiert, diesen Text |
| Strg+V | Link beim gewählten Eintrag einfügen |
| Entf | löschen, zur Bestätigung noch einmal |
| Strg+Z | rückgängig |
| Strg+1, 2, 3 | Beides, Filme, Serien, außer der Eintrag füllt das Fenster |
| Strg+L | sperren (nur mit Passwortschutz) |
| Strg+Komma | Einstellungen |
| Esc | schließt das Oberste: Rückfrage, Menü, Leiste, Fenster, Feld, Eintrag, Suche. Bei geteiltem Fenster bleibt der Eintrag stehen (§4.1) |

Tasten für den gewählten Eintrag wirken nicht, solange ein Textfeld den Fokus hat. Eine Übersicht aller Tasten steht in den Einstellungen.

---

## 9. Einstellungen

Jede Änderung gilt sofort. Alle Einstellungen liegen in der Datenbank (`settings`: `key`, `value`), keine in einer eigenen Datei. Dort stehen auch die Version, die zuletzt geschrieben hat, und `device_id`, eine beim ersten Start erzeugte UUID für einen späteren Abgleich.

### 9.1 Darstellung

| Einstellung | Auswahl | Anfangs |
|---|---|---|
| Design | „Blaue Stunde“, vor 1.0 auch „Violette Stunde“, jeweils mit dem Satz aus DESIGN.md | Blaue Stunde |
| Start mit | jeder Tab, vor 1.0 auch „Heute“ | Schaue ich |
| Gezeichnete Cover (vor 1.0) | an, aus | aus |
| Weniger Bewegung | wie im System, immer | wie im System |

**„Heute“** ist eine Startseite mit dem, was gerade läuft, neu Erschienenem, den nächsten Terminen und einem Vorschlag von der Merkliste. Der Tab erscheint nur, wenn „Start mit: Heute“ gewählt ist, und steht dann ganz links.

Die Textgröße übernimmt die App vom System. Sprache und Hell/Dunkel erscheinen erst, wenn es eine Auswahl gibt.

### 9.2 Datenschutz

| Einstellung | Auswahl | Anfangs |
|---|---|---|
| Passwortschutz | einschalten, ausschalten, Passwort ändern, neuer Wiederherstellungsschlüssel, alles neu verschlüsseln (§10) | Antwort vom ersten Start |
| Sperren bei Bildschirmsperre, Ruhezustand und Bildschirm aus | an, aus. **Ein** Schalter für alle drei | aus |
| Sperren ohne Eingabe | aus oder nach 1 bis 240 Minuten, vorgeschlagen 30 | aus |
| Zwischenablage leeren | aus oder nach 5 bis 600 Sekunden, vorgeschlagen 30 | aus |
| Aufnahmeschutz (nur Windows) | an, aus | aus |
| Protokoll | an, aus, ansehen, löschen | aus |

- Die beiden Schalter zum Sperren sind nur mit Passwortschutz zu sehen.
- Zwischenablage: Wird die App vor Ablauf der Zeit gesperrt oder beendet, leert sie sie sofort, aber nur, wenn noch der eigene Text darin steht.
- Das Protokoll enthält nur feste Ereignisse, nie Inhalte. Es behält die letzten 1.000.

### 9.3 Daten

| Punkt | Inhalt |
|---|---|
| Export, Import | s. §11 |
| Sicherungen | Anzahl, Datum und Größe, „Alle löschen“ |
| Gelöschte Einträge | Liste mit Titel und Datum. Einzeln oder alle „Wiederherstellen“ oder „Endgültig entfernen“. Das Entfernen fragt vorher und weist darauf hin, dass ältere Sicherungen und Exporte die Einträge noch enthalten können |
| Tags | Liste mit Anzahl der Einträge. Umbenennen, zusammenführen, löschen, unbenutzte löschen |

**Tags verwalten:** Wer einen Tag so umbenennt, dass es den Namen schon gibt, bekommt „Zusammenführen“ angeboten. Danach haben alle betroffenen Einträge den Zieltag genau einmal. Löschen nennt vorher die Zahl der Einträge. Alles davon lässt sich rückgängig machen.

### 9.4 Info

Version mit Datum, „Nach Updates suchen“ (§12.2), Pfad des Datenordners (zum Kopieren), Tasten, Hilfe mit den Grenzen des Schutzes, Lizenzen.

---

## 10. Passwortschutz

Verfahren und Dateien: [SECURITY-CONCEPT.md](docs/SECURITY-CONCEPT.md) §4.1, §4.8 und §4.9.

### 10.1 Erster Start

1. Die Frage „Daten mit Passwort schützen?“ erscheint **ohne Vorauswahl**, mit kurzem Text zu Nutzen und Risiko: Ohne Schutz kann jeder die Daten lesen, der an die Dateien kommt. Mit Schutz sind sie verloren, wenn Passwort und Wiederherstellungsschlüssel weg sind. Wird der Schutz erst später eingeschaltet, können auf SSDs und USB-Sticks lesbare Reste bleiben.
2. **Nein:** Die App startet.
3. **Ja:** Passwort zweimal eingeben, mit Anzeige der Stärke und dem Angebot, eine Passphrase zu erzeugen. Jedes Passwort außer einem leeren ist erlaubt.
4. Die App zeigt den **Wiederherstellungsschlüssel**: 28 Zeichen in Vierergruppen. Weiter geht es erst nach „Ich habe ihn aufgeschrieben“.
5. Die beiden Schalter zum Sperren (§9.2) stehen einmal direkt da, beide aus. Kurzer Hinweis: Bleiben sie aus, geht der Rechner mit offenen Daten schlafen.

Die Datenbank wird erst nach der Antwort angelegt. Bei „Ja“ gibt es sie deshalb nie unverschlüsselt. Bricht jemand vorher ab, beginnt der nächste Start wieder von vorn.

### 10.2 Wann die App gesperrt ist

| Auslöser | Verhalten |
|---|---|
| App schließen, Abmelden, Herunterfahren | Datenbank ist zu, der nächste Start fragt nach dem Passwort |
| „Sperren“, Strg+L | sofort |
| Bildschirmsperre, Ruhezustand, Bildschirm aus | nur wenn eingeschaltet |
| ohne Eingabe | nur wenn eingeschaltet. Es zählen Eingaben in der App, nicht am ganzen Rechner |
| Minimieren | sperrt nie |

**Beim Sperren:** Ein offenes Feld wird übernommen, wenn der Wert gültig ist. Ein ausgefülltes Fenster „Neuer Titel“ wird aufgehoben (§5). Danach schließt die App die Datenbank und verwirft alles Angezeigte. Läuft gerade ein Export, ein Import oder eine Umstellung der Verschlüsselung, wartet das Sperren, bis sie fertig sind. Ein laufender Download für ein Update wird abgebrochen.

### 10.3 Sperrbildschirm

- Ein Feld für das Passwort, „Entsperren“ und „Wiederherstellungsschlüssel verwenden“. Sonst nichts, keine Zahlen und keine Namen.
- Eingaben sind verdeckt und lassen sich kurz sichtbar machen.
- Während das Passwort geprüft wird (etwa eine Sekunde), bleibt das Fenster bedienbar und zeigt, dass es arbeitet.
- **Falsches Passwort:** „Das Passwort stimmt nicht.“ Der Text bleibt markiert stehen. Keine Wartezeit, keine Höchstzahl an Versuchen.
- **Wiederherstellungsschlüssel:** Leerzeichen, Trennzeichen sowie Groß- und Kleinschreibung sind egal, O gilt als 0, I und L gelten als 1. Bei einem Tippfehler sagt die App das, statt den Schlüssel falsch zu nennen. Danach muss sofort ein neues Passwort gesetzt werden.
- **Was vor dem Entsperren unbekannt ist:** Fensterposition und Aufnahmeschutz stehen in der verschlüsselten Datenbank. Der Sperrbildschirm beginnt deshalb in Standardgröße und ohne Aufnahmeschutz, er zeigt ja nichts Schützenswertes. Nach dem Entsperren gilt zuerst der Aufnahmeschutz, dann die Fensterposition, und erst danach erscheinen Inhalte. Wird die App im Betrieb gesperrt, bleibt beides, wie es ist.
- Nach dem Entsperren öffnet sich der Tab aus „Start mit“.

### 10.4 Ändern

Ist der Schutz schon an, fragt jede dieser Aktionen zuerst nach dem aktuellen Passwort.

| Aktion | Was passiert |
|---|---|
| **Passwort ändern** | Der Schlüssel der Datenbank wird neu verpackt, die Datenbank selbst bleibt gleich. Sicherungen im App-Ordner mit demselben Schlüssel bekommen das neue Passwort mit. Hinweis: Wer eine ältere Kopie der Dateien **und** das alte Passwort hat, kommt damit weiter an die Daten. Dann hilft „Alles neu verschlüsseln“ |
| **Neuer Wiederherstellungsschlüssel** | ersetzt den alten, sonst wie „Passwort ändern“ |
| **Alles neu verschlüsseln** | neuer Schlüssel für die Datenbank, neues Passwort oder das bisherige, neuer Wiederherstellungsschlüssel. Alte Sicherungen werden nach Rückfrage gelöscht, weil sie noch den alten Schlüssel haben. Kopien außerhalb des App-Ordners kann die App nicht ändern |
| **Einschalten** | wie §10.1, mit dem Hinweis auf mögliche Reste. Unverschlüsselte Sicherungen werden gelöscht. Liegen unverschlüsselte Exporte im App-Ordner, bietet die App an, auch sie zu löschen |
| **Ausschalten** | nach einer Warnung wird die Datenbank unverschlüsselt gespeichert |

Bei jeder Umstellung gilt: Bricht sie an irgendeiner Stelle ab (Absturz, Stromausfall, Stick gezogen), lässt sich danach entweder der alte oder der neue Stand vollständig öffnen.

---

## 11. Sicherungen, Export und Import

### 11.1 Automatische Sicherungen

- Die App legt sie an: vor jeder Umstellung des Datenbankformats, vor dem Ausschalten des Passwortschutzes und vor jedem Import. Vor dem Einschalten nicht: Die Sicherung wäre lesbar und müsste sofort wieder gelöscht werden, auf SSDs und USB-Sticks blieben davon Reste. Die alte Datenbank bleibt ohnehin unberührt, bis die neue fertig und geprüft ist.
- Jede Sicherung ist ein eigener Ordner unter `data/backups/` mit Datenbank **und** passender `bootstrap.json`. Ohne sie wäre eine verschlüsselte Sicherung nicht zu öffnen.
- Es bleiben die drei neuesten. Eine ältere wird erst gelöscht, wenn die neue vollständig geschrieben und geprüft ist.
- Zurückgeholt wird eine Sicherung über den Bildschirm für Fehler beim Start (§13.1).

### 11.2 Export

- Eine JSON-Datei mit Formatversion, App-Version, allen nicht gelöschten Einträgen, Durchgängen und Tags. Einstellungen, Gelöschtes und Protokoll sind nicht dabei.
- **Ziel:** Vorausgewählt ist `data/exports/`. Im Dialog der App lässt sich ein anderer, vorhandener Ordner eintippen, z. B. auf einem zweiten Stick. Die App merkt sich ihn nicht und schreibt dort nur diese eine Datei. Ein Hinweis sagt, dass sie dort liegen bleibt.
- **Dateiname:** neutral, nur mit Datum und Uhrzeit, z. B. `export-20261229-153000.json`. Vorhandene Dateien werden nie überschrieben. Danach zeigt die App den Pfad zum Kopieren.
- **Mit Passwortschutz:** verschlüsselt, wahlweise mit dem Passwort der App oder einem eigenen. Unverschlüsselt nur nach einer Warnung.
- **Ohne Passwortschutz:** unverschlüsselt, mit der Option „Mit Passwort schützen“. Liegt das Ziel außerhalb des App-Ordners, sagt der Hinweis deutlich, dass jeder die Datei lesen kann, und bietet diese Option direkt an.
- **Passwort des Exports:** Bei jedem verschlüsselten Export weist der Dialog darauf hin, dass der Wiederherstellungsschlüssel hier nicht hilft: Ohne das Passwort ist die Datei verloren. Ein späterer Wechsel des Passworts ändert ältere Exporte nicht.
- **Ziel nicht beschreibbar oder voll:** Meldung mit dem Grund, der Dialog bleibt offen. Eine halb geschriebene Datei wird entfernt.

### 11.3 Import

1. **Datei wählen** in einem eigenen Dialog der App: die Dateien aus `data/exports/` oder ein eingetippter Pfad.
2. **Prüfen**, ohne etwas zu ändern. Die App zeigt, wie viele Einträge neu, geändert, gleich oder ungültig sind.
3. **Bestätigen.** Die App legt eine Sicherung an und übernimmt alles in einem Schritt: entweder ganz oder gar nicht.
4. **Bericht** auf dem Bildschirm. Er nennt auch die Titel der Einträge, die nicht übernommen wurden, und warum. Im Protokoll stehen nur Zahlen.

| Fall | Verhalten |
|---|---|
| Eintrag schon da (gleiche `id`) | die Fassung mit dem neueren `updated_at` gilt. Ein zweiter Import derselben Datei ändert nichts |
| hier gelöscht, in der Datei vorhanden | bleibt gelöscht, außer der Nutzer wählt „Gelöschte wiederherstellen“ |
| gleicher Titel und gleiches Jahr, andere `id` | wird übernommen und im Bericht als mögliche Dublette genannt |
| Tag schon da | zusammengeführt über den Namen (§2.4) |
| Eintrag mit ungültigen Werten | wird nicht übernommen, steht im Bericht |
| Datei beschädigt, falsches Passwort | Meldung, nichts geändert |
| Formatversion neuer als die App | Meldung mit der Version, die sie geschrieben hat, nichts geändert |

---

## 12. Start, Ende, Fenster und Update

### 12.1 Start, Ende und Fenster

- **Reihenfolge beim Start:** Datenordner prüfen und sperren, Reste früherer Starts in `data/runtime/` löschen, `bootstrap.json` lesen, gegebenenfalls entsperren, Datenbank prüfen, Format umstellen, anzeigen.
- **Datenordner:** `data/` neben dem Ordner der App. `--data-dir <Pfad>` ersetzt ihn für Tests. Der Pfad muss vollständig sein und darf Leerzeichen, Umlaute und andere Sonderzeichen enthalten.
- **Selbsttest:** Mit `--self-test` startet die App wie gewohnt und beendet sich von selbst. Sie prüft den Datenordner, ändert die Größe ihres Fensters, legt einen Eintrag an, wartet, bis er im Fenster steht, verschlüsselt ihre Testdaten, öffnet sie wieder und legt noch einen an. Die Testdaten liegen im Ordner für temporäre Dateien, den der nächste Start löscht. Das Ergebnis ist nur der Exit-Code (die Zahl, die ein Programm beim Beenden hinterlässt): 0 in Ordnung, 1 unerwarteter Fehler, 10 `--data-dir` ungültig, 11 Datenordner nicht beschreibbar, 12 App läuft schon, 13 abgelehnt, weil im Datenordner schon Daten liegen. Echte Daten fasst er also nie an. Ob die App schon läuft, prüft er zuerst. Was dem Nutzer gehört, prüft er nur auf Verlangen: `--self-test=clipboard` kopiert einen erfundenen Link und wartet, bis ein anderes Programm etwas kopiert, `--self-test=<Link>` öffnet diesen Link im Browser.
- **Temporäre Dateien:** Jeder Start hat einen eigenen Ordner `data/runtime/<Prozessnummer>/`, weil Flutter ihn schon benutzt, bevor der Datenordner gesperrt ist.
- **Fenstertitel:** immer nur „MovieTracker“.
- **Größe und Position** werden beim Beenden gespeichert, ebenso „maximiert“. Beim ersten Start steht das Fenster in der Mitte und ist 1280 × 800 groß, höchstens so groß wie der Bildschirm. Kleiner als 400 × 560 geht nicht. Gemeint ist immer der Inhalt ohne Titelleiste und Rahmen. Liegt die gespeicherte Position außerhalb aller Bildschirme, erscheint das Fenster in der Mitte des Hauptbildschirms. Unter Linux mit Wayland bestimmt das System die Position.
- **Beenden** fragt nie nach, weil alles gespeichert ist. Offene Felder und „Neuer Titel“ werden wie beim Sperren behandelt (§10.2). Nur wenn Windows beim Herunterfahren die App beendet, ohne sie zu fragen, geht verloren, was gerade in einem offenen Feld des Eintrags steht.

### 12.2 Update

Nur auf Wunsch: Die App sucht nie von selbst, erinnert nicht und installiert nichts ohne Klick. Nach dem Klick auf „Laden“ läuft alles Weitere allein. Technik und Restrisiken: [SECURITY-CONCEPT.md](docs/SECURITY-CONCEPT.md) §4.10.

1. **Fragen:** „Nach Updates suchen“ zeigt zuerst: „MovieTracker verbindet sich mit GitHub. GitHub sieht dabei die IP-Adresse, und im Netzwerk ist die Verbindung erkennbar. Filmdaten werden nicht gesendet.“ Knöpfe: „Verbinden“, „Abbrechen“.
2. **Ergebnis:** „MovieTracker ist aktuell“ oder die neue Version mit Datum, Größe und Link zum Release. Stellt sie das Datenbankformat um, steht dabei, dass ältere Versionen die Daten danach nicht mehr öffnen. Liegt auch die App für das andere System im Ordner, weist der Text darauf hin, dass sie ebenfalls ein Update braucht.
3. **Laden:** „Von GitHub laden und aktualisieren“ ist die Zustimmung zur zweiten Verbindung. Fortschritt und „Abbrechen“ sind zu sehen. Danach prüft die App Signatur, Plattform, Größe, Prüfsumme und Version. Erst dann entpackt sie.
4. **Probestart:** Die neue Version startet im Arbeitsordner, ohne Fenster und ohne `data/` anzufassen. Erst wenn sie sich meldet, geht es weiter. Bis hierhin lässt sich alles abbrechen, ohne dass sich etwas geändert hat.
5. **Tausch:** Die App beendet sich wie in §12.1, ein Entwurf in „Neuer Titel“ bleibt erhalten. Ein Hilfsprogramm wartet, bis sie ganz geschlossen ist, tauscht `app-windows/` oder `app-linux/` und startet die neue Version. `data/` fasst es nicht an.
6. **Fertig:** Die neue Version meldet, dass sie läuft, bevor sie das Datenbankformat umstellt. Erst dann wird die alte gelöscht. Startet sie nicht oder beendet sie sich vor der Meldung, holt das Hilfsprogramm die alte zurück. Eine feste Wartezeit gibt es nicht, sie würde auf langsamen Sticks zu früh ablaufen. Nach der Umstellung des Formats gibt es keinen automatischen Rückweg.

- **Jeder Sprung geht per Klick**, auch über mehrere Versionen und auf eine neue Major-Version. Die Daten übernimmt die App immer selbst.
- **Notausgang:** Die signierte Beschreibung einer Version kann festlegen, dass sie sich nicht per Klick einspielen lässt, z. B. weil sich der Aufbau des App-Ordners ändert. Dann zeigt die App nur einen Hinweis und den Link. Geplant ist das für keine Version, aber schon verteilte Versionen müssen es verstehen.
- **Gleiche oder ältere Versionen** nimmt die App nie an.
- **Während** eines Exports, eines Imports oder einer Umstellung der Verschlüsselung startet kein Update.
- **Arbeitsordner** ist `update/` neben `data/`. Er liegt nicht in `data/runtime/`, weil die App dort bei jedem Start aufräumt. Reste räumt sie auf, sobald sie wieder läuft.
- **Von Hand** geht es weiterhin: `app-windows/` oder `app-linux/` ersetzen, `data/` bleibt.

---

## 13. Fehlerfälle

Jede Meldung sagt drei Dinge: was passiert ist, was das für die Daten heißt und was der Nutzer tun kann. Meldungen beim Start und bei unerwarteten Fehlern bestehen nur aus festem Text und einem Code, nie aus Inhalten der Datenbank.

### 13.1 Beim Start

Diese Fehler zeigt ein eigener, einfacher Bildschirm. Die App ändert dabei nichts an den vorhandenen Dateien.

| Fall | Meldung und Auswahl |
|---|---|
| Datenordner schreibgeschützt oder nicht anlegbar | nennt den Pfad. „Erneut versuchen“, „Beenden“. Nur lesen ist nicht vorgesehen |
| `--data-dir` ohne vollständigen Pfad | „Der angegebene Datenordner ist ungültig.“ Nur „Beenden“. Die App weicht nie auf den normalen Ordner aus, sonst träfe ein Tippfehler im Test echte Daten |
| App läuft schon mit diesen Daten | „MovieTracker ist schon geöffnet.“ „Erneut versuchen“, „Beenden“. Nach einem Absturz darf die Sperre nicht hängen bleiben |
| Datenbank beschädigt | „Sicherung einsetzen“, wenn es eine gibt, mit deren Datum. „Beenden“ |
| Datenbank stammt aus einer neueren Version, z. B. nach einem Update unter dem anderen System | nennt die Version, die sie zuletzt geschrieben hat. „Nach Updates suchen“ (§12.2), „Beenden“ |
| Umstellen des Formats schlägt fehl | die Daten stehen wieder wie vorher. „Erneut versuchen“, „Beenden“ |
| `bootstrap.json` fehlt, Datenbank unverschlüsselt | keine Meldung, die Datei wird neu angelegt |
| `bootstrap.json` fehlt, ist beschädigt oder gehört zu einer anderen Datenbank, Datenbank verschlüsselt | ohne die passende Datei lässt sich die Datenbank nicht öffnen. „Sicherung einsetzen“, „Erneut versuchen“, „Beenden“ |
| `bootstrap.json` da, Datenbank fehlt | „Sicherung einsetzen“, „Neu beginnen“ (mit Rückfrage), „Beenden“ |
| zu wenig Arbeitsspeicher zum Entsperren | nennt die nötige Menge. „Erneut versuchen“ |

**Sicherung einsetzen:** Die bisherigen Dateien werden nicht gelöscht, sondern in einen eigenen Ordner unter `data/backups/` verschoben. Er zählt nicht zu den drei Sicherungen und steht mit in der Liste (§9.3).

### 13.2 Im Betrieb

| Fall | Verhalten |
|---|---|
| Speichern schlägt fehl, z. B. Datenträger voll | die Ansicht zeigt wieder den gespeicherten Wert, der Hinweis nennt den Grund und bietet „Erneut versuchen“ an. Ein offenes Fenster „Neuer Titel“ bleibt ausgefüllt stehen |
| Datenordner nicht mehr erreichbar, z. B. Stick gezogen | ein Balken oben bleibt stehen, bis der Ordner wieder da ist. Änderungen nimmt die App so lange nicht an |
| Kopieren schlägt fehl | „Der Link konnte nicht kopiert werden.“, bei Text aus einem Feld „Der Text konnte nicht kopiert werden.“ Nie so tun, als hätte es geklappt |
| Ein anderes Programm blockiert die Zwischenablage beim Einfügen | „Die Zwischenablage lässt sich gerade nicht lesen.“ |
| Browser lässt sich nicht öffnen | „Der Link ließ sich nicht öffnen.“ mit „Link kopieren“ |
| Datum am Rechner springt zurück | nichts geht verloren. Ein Datum, das dadurch in der Zukunft liegt, bleibt stehen |
| unerwarteter Fehler | kurze Meldung mit Code. Kein Fehlerbericht wird gesendet oder außerhalb des App-Ordners abgelegt |

### 13.3 Beim Update

In jedem dieser Fälle bleiben die Daten unberührt.

| Fall | Verhalten |
|---|---|
| kein Netz, GitHub nicht erreichbar, Download abgebrochen | Meldung mit Grund und „Erneut versuchen“. Die alte Version läuft weiter |
| Signatur, Prüfsumme, Größe oder Plattform falsch | „Die Datei ist nicht echt oder beschädigt.“ Sie wird gelöscht und nie entpackt |
| Datenträger voll, App-Ordner schreibgeschützt | Meldung mit Grund und nötigem Platz, vor dem Laden geprüft |
| Probestart scheitert | Meldung mit Code. Die alte Version bleibt |
| Tausch scheitert, z. B. weil ein Virenscanner Dateien festhält | einige Versuche, dann startet wieder die alte Version. Sie zeigt den Ordner mit der geprüften neuen und erklärt den Tausch von Hand |
| Stick gezogen oder Strom weg, genau während des Tauschs | für einen kurzen Moment kann der App-Ordner fehlen. Beide Versionen liegen dann in `update/` und lassen sich von Hand zurückschieben. Das steht in der README |

### 13.4 Grenzfälle, die immer funktionieren müssen

- Titel mit 300 Zeichen, auch ohne Leerzeichen, und mit fremden Schriftzeichen oder Emojis
- 200 % Textgröße im schmalen Fenster, Titel über zwei Zeilen
- keine Einträge und 5.000 Einträge
- Einträge, bei denen alle freiwilligen Felder leer sind, in jedem Filter und jeder Sortierung

---

## 14. Nicht in 1.0

Englisch, heller Modus, Statistiken, Kacheln, Poster, Titel online nachschlagen, Android und Abgleich zwischen Geräten. Ideen für später sammelt [docs/PLAN.md](docs/PLAN.md) §6.

Eine automatische Suche nach Updates ist bewusst nicht vorgesehen. Außerdem bewusst nicht einstellbar: Akzentfarbe, Standardsortierung, Standardfilter, Breite der Seitenleiste und Schrittweite der Note.
