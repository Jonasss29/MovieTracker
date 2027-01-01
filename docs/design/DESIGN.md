# MovieTracker – Design

> Stand: 2027-01-01 · Ergebnis des Design-Schritts in Phase 2 ([PLAN.md](../PLAN.md) §6)

## 1. Was verbindlich ist

| Quelle | Rolle |
|---|---|
| Dieses Dokument | **verbindlich** für Farben, Maße, Schrift und die Gestaltungsregeln. Sobald das Hauptfenster sie braucht (Phase 4), stehen die Werte als Design-Tokens im Code, und §5 und §6 verweisen nur noch dorthin. Bis dahin enthält der Code nur die Werte, die er schon benutzt, und dieses Dokument gilt |
| [SPEC.md](../../SPEC.md) | **verbindlich** für das Verhalten: Abläufe, Felder, Tasten, Fehlerfälle |
| [prototype/index.html](prototype/index.html) | klickbarer Entwurf **zum Nachsehen**, nicht verbindlich. Er wird bei späteren Änderungen nicht nachgezogen |

Ob zusätzlich wenige Bildvergleiche in der CI vor ungewollten Änderungen warnen, wird in Phase 4 entschieden.

**Entwurf öffnen:** `prototype/index.html` im Browser. Die helle Leiste oben gehört nicht zur App, sie schaltet Design, Fensterbreite und Beispieldaten um. Alle Titel, Notizen und Links sind erfunden.

**Hier weicht die App vom Entwurf ab:**
- **Titelleiste:** Der Entwurf zeichnet eine eigene, die App nutzt die eingefärbte Leiste des Systems (§3).
- **Schmales Fenster mit großer Schrift:** Titel dürfen über zwei Zeilen gehen. Der Entwurf kürzt sie.
- **„Neuer Titel“** liegt in der App auf Strg+N. Im Entwurf ist es Strg+E, weil der Browser Strg+N belegt.
- **Cover** sind im Entwurf nur Platzhalter. Für die App werden sie vor Phase 7 neu entworfen.

## 2. Entscheidungen

| Thema | Entscheidung |
|---|---|
| Hauptfenster | ruhige Tabelle, der Eintrag öffnet sich als Seitenleiste rechts. Keine Kacheln |
| Fenster teilen | Umschalter oben rechts: Die Seitenleiste bleibt stehen und folgt der Auswahl. Im breiten Fenster anfangs an, im mittleren aus, die App merkt sich die Wahl je Fenstergröße. Im schmalen Fenster füllt der Eintrag das ganze Fenster |
| Filme / Serien | Schalter **Beides · Filme · Serien** in der Kopfzeile. „Beides“ zeigt eine gemischte Liste |
| Tabs | Alle, Schaue ich, Merkliste, Demnächst, Wartet auf Folgen, Pausiert, Gesehen, Abgebrochen. Start auf „Schaue ich“, in den Einstellungen änderbar („Start mit“) |
| Eintrag | liest sich wie eine Seite, ein Klick auf einen Wert ändert ihn |
| Neuer Titel | eigenes Fenster, auch aus der Schnellsuche (Strg+K). Die Felder richten sich nach dem Status, vorausgewählt ist „Merkliste“ |
| Löschen | Rückfrage an derselben Stelle, danach Rückgängig |
| Termine | eigener Tab „Demnächst“, Termin eintippen (`3/27`, `März`, `14.3.27`) |
| Standard-Design | **Blaue Stunde**, Schrift **Figtree**. Der Name steht in den Einstellungen, mit dem Satz „Nachtblau mit warmem Licht am Horizont“ |
| Zweites Design | **Violette Stunde**, „Dämmerviolett mit rosa Schein am Horizont“. Gleiche Formen, nur andere Farben. Kommt vor 1.0 |
| Titelleiste | die des Systems, eingefärbt wie der obere Rand des Himmels, ohne zusätzliches Paket |
| Startseite „Heute“ | weitere Auswahl bei „Start mit“, der Tab erscheint nur dann. Kommt vor 1.0 |
| Gezeichnete Cover | eigene Einstellung, anfangs aus. Kommen vor 1.0 |
| Weggelassen | Poster, Laufzeit, Folgen je Staffel, Originaltitel, Anbieter, mehrere Links, Regie und Besetzung |

## 3. Regeln

**Farbe**
- Die Akzentfarbe heißt „hier drücken“: nur für den wichtigsten Knopf, den Tastaturfokus und die Aktion in einem Hinweis.
- Neu Erschienenes hat eine eigene Farbe, der Favoritenstern ebenso. Keine davon wird für etwas anderes benutzt.
- Farbe trägt nie allein eine Bedeutung. Der Status steht immer auch als Wort da.
- Text erreicht mindestens 4,5 : 1 Kontrast zum Hintergrund.
- Farben, Rundungen, Zeilenhöhen und Schrift kommen immer aus dem aktiven Design, nie direkt aus einer Ansicht.

**Aufbau**
- Schalter und Tabs stehen fest. Sie springen nicht, wenn sich die Ansicht darunter ändert.
- Drei Stufen, gemessen in logischen Pixeln:

| Stufe | Fenster ab | Tabelle ab (ohne feste Seitenleiste) |
|---|---|---|
| breit | 1000 | 900 |
| mittel | 640 | 600 |
| schmal | darunter | darunter |

- Bei größerer Textgröße gelten die Stufen für die Breite geteilt durch die Textgröße: Bei 200 % verhält sich ein Fenster mit 1200 wie eines mit 600.
- Im schmalen Fenster steht der Titel allein in der ersten Zeile, Stand, Jahr und Notiz darunter.
- Im schmalen Fenster passen nicht alle Tabs nebeneinander. Ein Pfeil öffnet die Liste aller Tabs, ein Punkt daran zeigt, dass etwas neu erschienen ist.
- Im mittleren Fenster entfällt „Strg K“ im Suchfeld, damit „Suchen oder merken“ ganz lesbar bleibt.

**Bedienung**
- Klickflächen sind mindestens 24 px groß, im schmalen Fenster 36 bis 40 px.
- Tabwechsel mit ← →, Mausrad über den Tabs und im schmalen Fenster durch Wischen. Jeder Tab merkt sich Auswahl, Sortierung und Position. Ein Klick auf den aktiven Tab führt nach oben.
- Die Reihenfolge der Liste bleibt stehen, während man Einträge ändert. Sonst würde „+1“ die Zeile unter dem Zeiger wegziehen.
- Die Tab-Taste geht Bereich für Bereich durch: Kopfzeile, Tabs, Liste, Seitenleiste. Füllt der Eintrag das Fenster, ist alles darunter gesperrt.
- Löschen: Der Mülleimer klappt nach links zu „Löschen?“ aus und bleibt selbst, wo er war. Die Frage gilt nur für diesen Eintrag und endet nach 4 Sekunden, mit Esc und bei jeder anderen Aktion. Doppelklick und gedrückt gehaltene Taste löschen nicht.
- Symbole sind selbst gezeichnet und wachsen bis zum 1,5-Fachen mit der Textgröße mit.

**Bewegung**
- Farbwechsel und Fenster brauchen 180 ms, gedrückte Knöpfe werden auf 96 % verkleinert.
- Meldet das System „weniger Bewegung“, bewegt sich nichts.

**Titelleiste**
- Unter Windows 10 lässt sie sich nur dunkel stellen, unter Linux bestimmt je nach Oberfläche das System die Farbe. Beides ist in Ordnung.

## 4. Himmel

Der Hintergrund liegt hinter dem ganzen Fenster. Drei Verläufe, von unten nach oben gemalt:

| Ebene | Form | Farben |
|---|---|---|
| Grund | linear, 176° (fast senkrecht) | `skyTop` 0 %, `skyMiddle` 55 %, `skyBottom` 100 % |
| Horizont | Ellipse, Mitte bei 70 % / 112 %, Radien 120 % / 46 % | `skyHorizon` in der Mitte, durchsichtig ab 76 % |
| Lichtschein | Ellipse, Mitte bei 82 % / 108 %, Radien 58 % / 34 % | `skyGlow` in der Mitte, durchsichtig ab 74 % |

Prozentwerte beziehen sich auf Breite und Höhe des Fensters.

## 5. Farben

Schreibweise wie in Flutter: `AARRGGBB`, die ersten zwei Stellen sind die Deckkraft (in CSS stehen sie hinten).

| Token | Bedeutung | Blaue Stunde | Violette Stunde |
|---|---|---|---|
| `text` | Schrift | `FFEDF1F8` | `FFF1EFF7` |
| `dim` | Schrift, gedämpft | `FFB6C3DA` | `FFC1B8D8` |
| `selectedDim` | gedämpfte Schrift in der gewählten Zeile | `FFB6C3DA` | `FFCFC6E4` |
| `placeholder` | Platzhalter in Feldern | `FFB3BED0` | `FFC1B8D8` |
| `accent` | wichtigster Knopf, Fokus, Aktion im Hinweis | `FFF0C6A2` | `FFCBB9FF` |
| `onAccent` | Schrift darauf | `FF33200F` | `FF231645` |
| `accentHover` | wichtigster Knopf unter dem Zeiger | `FFFFDCC0` | `FFDFD3FF` |
| `news` | neu Erschienenes | `FFB7D2FF` | `FFA9E5D6` |
| `onNews` | Schrift darauf | `FF0D2145` | `FF0B332A` |
| `favourite` | Favoritenstern | `FFEFD38F` | `FFECCA86` |
| `error` | Fehlertext | `FFFFB9AE` | `FFFFADB9` |
| `danger` | Löschen, zweite Stufe | `FF8A2A38` | `FF8A2A38` |
| `onDanger` | Schrift darauf | `FFFFFFFF` | `FFFFFFFF` |
| `selected` | gewählte Zeile | `26A9C4F0` | `33A48BF5` |
| `rowHover` | Zeile unter dem Zeiger | `0BFFFFFF` | `0BFFFFFF` |
| `surface` | Fläche, z. B. Kasten „Stand“ | `0CFFFFFF` | `0CFFFFFF` |
| `sheet` | feste Seitenleiste | `0DFFFFFF` | `0DFFFFFF` |
| `raised` | Knöpfe und Felder | `16FFFFFF` | `16FFFFFF` |
| `raisedHover` | dasselbe unter dem Zeiger | `29FFFFFF` | `29FFFFFF` |
| `iconHover` | Symbolknopf unter dem Zeiger | `21FFFFFF` | `21FFFFFF` |
| `wideButton` | breiter Knopf in der Seitenleiste | `1AFFFFFF` | `1AFFFFFF` |
| `wideButtonHover` | dasselbe unter dem Zeiger | `2EFFFFFF` | `2EFFFFFF` |
| `segmentOn` | aktive Stellung im Schalter | `26FFFFFF` | `26FFFFFF` |
| `tabOn` | aktiver Tab | `1CFFFFFF` | `3DA48BF5` |
| `tabOnCount` | Zahl am aktiven Tab | `FFB6C3DA` | `FFD9CCFF` |
| `line` | Trennlinie | `17FFFFFF` | `17FFFFFF` |
| `miniLine` | Rand von „+1“ | `3DFFFFFF` | `3DFFFFFF` |
| `selectedMiniLine` | dasselbe in der gewählten Zeile | `3DFFFFFF` | `99A48BF5` |
| `dashes` | gestrichelte Linie unter änderbaren Werten | `FF415A83` | `FF55487B` |
| `scrollThumb` | Bildlaufleiste | `FF354A6B` | `FF463B65` |
| `ground` | Grund ohne Himmel, z. B. Eintrag im schmalen Fenster | `FF14203A` | `FF1C1735` |
| `header` | Kopfzeile der Tabelle | `F514213A` | `F51D1836` |
| `glass` | schwebende Seitenleiste, Fenster, Schnellsuche | `F71A2742` | `F7231D40` |
| `popup` | Menüs und Vorschläge | `FF28395C` | `FF382F5C` |
| `popupLine` | Rand davon | `24FFFFFF` | `24FFFFFF` |
| `toast` | Hinweis unten | `F7283A5E` | `F7382F5C` |
| `toastLine` | Rand davon | `2EFFFFFF` | `2EFFFFFF` |
| `veil` | Abdunkeln hinter einem Fenster | `A6050A14` | `A607050F` |
| `skyTop` | Himmel oben, zugleich Titelleiste | `FF0C1526` | `FF110E20` |
| `skyMiddle` | Himmel Mitte | `FF12203A` | `FF1A1631` |
| `skyBottom` | Himmel unten | `FF1A2C4E` | `FF282049` |
| `skyHorizon` | heller Horizont | `9933507F` | `9954408C` |
| `skyGlow` | Lichtschein | `80A0644A` | `80A4587F` |

Der Hinweis unten hat einen Schatten: 16 px nach unten, 44 px weich, Schwarz mit 73 % Deckkraft. Seine Aktion, z. B. „Rückgängig“, steht in `accent`.

## 6. Schrift und Maße

**Schrift:** Figtree (SIL Open Font License 1.1, Lizenztext liegt bei der Schriftdatei), um 1 % vergrößert. Ziffern in Tabellen sind gleich breit.

| Verwendung | Größe / Stärke | Zeilenhöhe |
|---|---|---|
| Text, Titel in der Liste, Knöpfe | 14,5 / 400 | 20 |
| aktiver Tab, aktive Stellung, wichtigster Knopf | 14,5 / 600 | 20 |
| Notiz, Kopfzeile der Tabelle, Feldnamen, kleine Knöpfe | 13 / 400 | 18 |
| Zahl am Tab, „2 neu“ | 12 / 400, 12 / 600 | 18 |
| Stand im Eintrag | 17 / 600 | 24 |
| Titel im Eintrag | 27 / 500 | 32 |
| … ab 35 Zeichen | 23 / 500 | 28 |
| … ab 65 Zeichen | 19 / 600 | 24 |

Zeilenhöhen sind immer ganze, gerade Pixel. Flutter setzt Text auf ganze Pixel, bei anderen Höhen sitzt er bis zu 1,5 px zu tief.

| Maß | breit, mittel | schmal |
|---|---|---|
| Zeile der Liste | 42 | 54 |
| Kopfzeile der Tabelle | 32 | entfällt |
| Suchfeld, „Neu“ | 38 | 38 |
| Schalter Beides / Filme / Serien | 38 | 46 |
| Tab | 38 | 42 |
| Knopf im Eintrag | 30, breiter Knopf 34 | 40 |
| „+1“ | 40 × 28 | 42 × 36 |
| Symbolknopf (Symbol 18) | 32 | 40 |
| Seitenleiste, Breite | 400 | ganzes Fenster |
| Suchfeld, Breite im breiten Fenster | 370 | – |

| Rundung | px |
|---|---|
| Knöpfe, Suchfeld, Tabs, Tags | ganz rund |
| Felder | 11 |
| Zeile der Liste | 12 |
| Kasten im Eintrag | 14 |
| Seitenleiste, Menüs | 16 |
| Fenster, Schnellsuche, Hinweis unten | 18 |

## 7. Erkenntnisse aus der Gegenprobe in Flutter

Das Design wurde als Wegwerf-App nachgebaut und gemessen (Laptop, AMD Radeon 780M, 60 Hz, 633 Einträge, Release-Build). Der Code liegt auf dem Branch `spike/phase-2-design` und wird nicht gemergt.

| Ablauf | Bilder rechtzeitig (höchstens 16,7 ms) |
|---|---|
| Scrollen, Pfeiltasten, Tabwechsel | 100 % |
| Fenstergröße ändern | 63 %, rund 57 Bilder je Sekunde. Ein leeres Flutter-Fenster schafft 83 bis 93 % bei 62 |

**Für Phase 3 und 4:**
- **Himmel** einmal als Bild berechnen und dann nur strecken. Bei jedem Bild neu gezeichnet fällt das Ändern der Fenstergröße auf rund 23 Bilder je Sekunde. Ein Rauschen von einer Helligkeitsstufe gehört gleich mit ins Bild, sonst zeigen sich Streifen.
- **Liste:** Zeilen beim Tabwechsel wiederverwenden, also kein Schlüssel je Eintrag.
- **Start unter Windows:** Grundfläche des Fensters dunkel färben **und** `WS_CLIPCHILDREN` setzen. Nur eines davon führt zu weißem Aufblitzen oder zu einem manchmal leeren Fenster.
- **Tab-Taste:** Bereiche mit `FocusTraversalGroup` zusammenfassen, sonst springt der Fokus oder bleibt in den Tabs hängen.
- **Weniger Bewegung:** Flutter meldet die Windows-Einstellung nicht weiter, der Runner muss sie selbst lesen. Unter Linux kommt sie an.
- **Auswahllisten** brauchen ein eigenes Menü.
- **Fremde Schriftzeichen** (z. B. Japanisch, Emojis) kommen aus den Schriften des Systems. Unter Linux fehlen sie, wenn dort keine passenden installiert sind.
- **Zweites Design:** Violette Stunde brauchte nur andere Werte, keinen eigenen Code.

**Nicht geprüft:** Windows 10, Bildschirme mit mehr als 60 Hz, Akkubetrieb, Linux außerhalb von WSL, Bildschirmleser, wirklich umgestellte Windows-Einstellung „weniger Bewegung“.
