# MovieTracker – Design

> Stand: 2027-01-01 · Ergebnis des Design-Schritts in Phase 2 ([PLAN.md](../PLAN.md) §6)

## 1. Was verbindlich ist

| Quelle | Rolle |
|---|---|
| Dieses Dokument | **verbindlich** für die Gestaltungsregeln, den Himmel und die Maße in §6 |
| [design_tokens.dart](../../app/lib/design/design_tokens.dart) | **verbindlich** für Farben, Schrift, Rundungen und Zeilenhöhen beider Designs, mit der Bedeutung jedes Werts |
| [SPEC.md](../../SPEC.md) | **verbindlich** für das Verhalten: Abläufe, Felder, Tasten, Fehlerfälle |
| [prototype/index.html](prototype/index.html) | klickbarer Entwurf **zum Nachsehen**, nicht verbindlich. Er wird bei späteren Änderungen nicht nachgezogen |

Ob zusätzlich wenige Bildvergleiche in der CI vor ungewollten Änderungen warnen, ist noch offen ([PLAN.md](../PLAN.md) §8).

**Entwurf öffnen:** `prototype/index.html` im Browser. Die helle Leiste oben gehört nicht zur App, sie schaltet Design, Fensterbreite und Beispieldaten um. Alle Titel, Notizen und Links sind erfunden.

**Hier weicht die App vom Entwurf ab:**
- **Titelleiste:** Der Entwurf zeichnet eine eigene, die App nutzt die eingefärbte Leiste des Systems (§3).
- **Schmales Fenster mit großer Schrift:** Ab 150 % dürfen Titel über zwei Zeilen gehen, und alle Zeilen sind dafür hoch genug. Der Entwurf kürzt die Titel.
- **Gedämpfte Schrift** in der gewählten Zeile, in der Zeile unter dem Zeiger und im Eintrag ist heller als im Entwurf, damit sie überall lesbar ist (`selectedDim`).
- **„Wartet auf“** ist ausgeschrieben, „Staffel 4, Folge 6“ statt „S4 F6“.
- **„Neuer Titel“** liegt in der App auf Strg+N. Im Entwurf ist es Strg+E, weil der Browser Strg+N belegt.
- **„Gesehen am“** ist ein Textfeld wie der Termin, mit Erklärung darunter. Der Entwurf nutzt den Kalender des Browsers.
- **Hinweis unten:** Ist „Neuer Titel“ im schmalen Fenster offen, steht er über dessen Knöpfen statt darauf. In breiteren Fenstern bleibt unter „Neuer Titel“ immer Platz für ihn. Tasten nennt er nur, wo sie gerade wirken, und nicht im schmalen Fenster.
- **Eintrag über der Liste:** Er ist undurchsichtig. Im Entwurf scheint die Liste verschwommen durch, das kostet viel Rechenleistung.
- **Felder im Eintrag** sind dunkler als ihre Umgebung, nicht heller (`sheetField`). Sonst wären die Beispiele in leeren Feldern dort, wo der Lichtschein liegt, kaum zu lesen.
- **Durchgänge und „Zuletzt“** sind im Eintrag ebenfalls Textfelder, mit dem Datum in Worten darunter.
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
| Link zum ersten Mal öffnen | Frage im Kasten des Eintrags, unter den Knöpfen für den Link und durch eine Linie abgesetzt. Kein Fenster, nichts wird verdeckt |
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

- **Der Eintrag** steht bei geteiltem Fenster rechts neben Kopfzeile, Tabs und Liste. Sonst liegt er unterhalb der Tabs rechts über der Liste, im schmalen Fenster füllt er alles.
- **Teilen lässt sich das Fenster ab 812.** Dann bleiben der Liste 400, so viel wie im kleinsten Fenster. Darunter fehlt der Knopf. Ist die Tabelle neben dem Eintrag schmal, steht der Knopf unter den Tabs neben der Auswahlliste zum Sortieren.
- Ist die Kopfzeile schmaler als 700, zeigt „Neu“ nur das Plus.
- Bei größerer Textgröße gelten alle diese Breiten für die Breite geteilt durch die Textgröße: Bei 200 % verhält sich ein Fenster mit 1200 wie eines mit 600.
- Im schmalen Fenster steht der Titel allein in der ersten Zeile, Stand, Jahr und Notiz darunter. Tag-Filter, Favoriten und die Auswahlliste zum Sortieren stehen dort unter den Tabs.
- Alle Zeilen einer Liste sind gleich hoch. So findet die App jede Stelle sofort, auch bei Tausenden Einträgen.
- Wird das Fenster breiter oder schmaler, bleibt die oberste Zeile dieselbe.
- Passen nicht alle Tabs nebeneinander, öffnet ein Pfeil die Liste aller Tabs. Im schmalen Fenster ist das immer so, im mittleren je nach Breite und Länge der Zahlen. Ein Punkt am Pfeil zeigt, dass etwas neu erschienen ist.
- Unterhalb des breiten Fensters heißt der Tab „Wartet auf Folgen“ kurz „Wartet“. Im mittleren ist die Schrift der Tabs außerdem so klein wie die einer Notiz.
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

Alle Werte stehen in [design_tokens.dart](../../app/lib/design/design_tokens.dart), jeder mit seiner Bedeutung. Was in beiden Designs gleich ist, steht dort nur einmal.

## 6. Schrift und Maße

**Schrift:** Figtree (SIL Open Font License 1.1, Lizenztext liegt bei der Schriftdatei). Größen, Zeilenhöhen der Schrift, Rundungen und Höhen der Listenzeilen stehen ebenfalls in [design_tokens.dart](../../app/lib/design/design_tokens.dart).

Zeilenhöhen sind immer ganze, gerade Pixel. Flutter setzt Text auf ganze Pixel, bei anderen Höhen sitzt er bis zu 1,5 px zu tief.

Diese Maße sind in jedem Design gleich und stehen im Code dort, wo sie gebraucht werden:

| Maß | breit, mittel | schmal |
|---|---|---|
| Suchfeld, „Neu“ | 38 | 38 |
| Schalter Beides / Filme / Serien | 38 | 46 |
| Tab | 38 | 42 |
| Knopf im Eintrag | 30, breiter Knopf 34 | 40 |
| Wert im Eintrag, Durchgang | 28 | 36 |
| Titel im Eintrag | 40 | 40 |
| Jahr im Eintrag | 26 | 40 |
| Spalte mit den Namen der Werte, Breite | 80 | 80 |
| „+1“ | 40 × 28 | 42 × 36 |
| Tag-Filter, Auswahlliste zum Sortieren | 34 | 40 |
| Symbolknopf (Symbol 18) | 32 | 40 |
| Textfeld | 34 | 40 |
| Titel und Jahr in „Neuer Titel“ | 40 | 40 |
| − und + neben einer Zahl | 30 | 36 |
| Tag im Feld „Tags“ | 26 | 36 |
| Knöpfe in „Neuer Titel“ | 38 | 38 |
| Knöpfe der Frage vor dem ersten Link | 38 | 40 |
| Seitenleiste, Breite | 400 | ganzes Fenster |
| Seitenleiste, Abstand zum Rand des Fensters | 12 | – |
| „Neuer Titel“, Breite | 520 | ganzes Fenster |
| Suchfeld, Breite im breiten Fenster | 370 | – |

Knöpfe, Suchfeld, Tabs und Tags sind ganz rund. Bei größerer Textgröße wächst in allen Höhen nur der Text, der Rand darum bleibt.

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
