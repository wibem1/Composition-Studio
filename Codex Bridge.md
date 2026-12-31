# Codex Bridge 1

Die Bridge startet mit Composition Studio. Sie schreibt unter dem REAPER-Ressourcenpfad in `CompositionStudioBridge/`. Das Hauptskript und `Codex Bridge.lua` müssen nebeneinander liegen. Die Bridge benötigt keinen Netzwerkdienst.

1. `state.json` lesen. Nur bei aktuellem Zeitstempel (höchstens 5 Sekunden alt) und Status `idle` senden. Der Zeitstempel ist Unixzeit in Sekunden. `session` und `projectId` unverändert übernehmen. Weitere Zustände sind `busy`, `pending` und `error`.
2. Einen Auftrag als UTF-8-JSON in eine temporäre Datei im selben Ordner schreiben, schließen und atomar als `request.json` bereitstellen. Nur ein Absender und ein Auftrag gleichzeitig. Niemals eine vorhandene Datei ersetzen. `processing.json` ist intern.
3. `results/<requestId>.json` lesen. `ready` bedeutet gespeichert, `applied` bedeutet vom Benutzer übernommen. Bei Abbruch bleibt der Vorschlag bereit. Bei `rejected` steht der Grund in `detail`. Fehler ohne gültige ID stehen in `error.json`. IDs nie wiederverwenden. Bei ausbleibender Antwort erst Status und Verlauf prüfen.
4. Übernahme ausschließlich in Composition Studio über „Änderungen anwenden“. Frühere Vorschläge sind im Verlauf wählbar. Das Projekt behält seine Tempo- und Taktkarte. Die normale MIDI-Erzeugung einschließlich GM-Programmen und HALion-Initialisierung bleibt erhalten.

## Felder

- `protocol` ist 1, `command` ist `submit_composition`, `mode` ist `proposal`, `tempoPolicy` ist `preserve`.
- `requestId` enthält genau 32 kleine Hexzeichen. `session` und `projectId` stammen aus dem aktuellen Status.
- `composition` enthält das bestehende Engine-JSON mit `title`, `bpm` (20 bis 400), `timeSignature` (z. B. [4,4]) und `tracks`. Tempoangaben werden geprüft, aber nicht angewendet.
- Jede neue Spur enthält einen eindeutigen `name`, `channel` (0 bis 15), `program` (0 bis 127) und `notes`. Jede Note enthält [Start in Vierteln ab Projektanfang, Dauer in Vierteln, MIDI-Tonhöhe, Velocity]. Optional sind `ccEvents` je Spur und `pedalEvents` auf Kompositionsebene möglich.
- Maximal 1 MiB, 128 nicht leere Spuren und 20000 Noten. Keine Instrumenteninstanziierung, keine Bearbeitung vorhandener Spuren, kein externes Anwenden.

Das Protokoll ist für lokale, vertrauenswürdige Absender gedacht. Die Sitzungskennung vermeidet veraltete Aufträge und dient nicht als Passwort. Beim Schließen kann die letzte Statusdatei liegen bleiben.

## Phase 2 · Revolt

Ab `phase=2` enthält `state.json` eine `trackList` mit Namen, Spur-GUID, FX-Anzahl und beim ersten MIDI-Item dessen GUID und Notenzahl. Die Beschränkung auf reine Kompositionsvorschläge oben gilt für `submit_composition`. Zwei separate lokale Befehle ändern das Projekt direkt. Sie sind nur im Leerlauf bei gestopptem Transport verfügbar. Keine automatische Einrichtung beim Start.

Beide Aufträge brauchen `protocol=1`, eine neue `requestId`, aktuelle `session`, `projectId`, `expires` als Unixzeit höchstens 60 Sekunden in der Zukunft sowie `trackGuid`, `itemGuid` und `proposalId` aus derselben Zeile. Die Nummer der Spur ist rein informativ.

1. Nur für `eligible=true` und nach Prüfung des Zielnamens die aktuellen IDs aus rvps_status als Liste `before` an `ensure_instrument` senden. Der Befehl lädt ausschließlich die VST3-Vollversion auf einer leeren FX-Kette und schaltet die drei ursprünglichen GM-Startbefehle stumm. REAPER-Undo ist verfügbar. Auf `awaiting_mcp` warten und `detail.fxGuid` übernehmen.
2. Erneut rvps_status lesen. Nur wenn genau eine neue VST3-Instanz in REAPER erscheint und alle früheren IDs erhalten bleiben, diese per ID eindeutig benennen. Status und Namen erneut prüfen. Bei Unklarheit stoppen.
3. `bind_instance` mit `fxGuid`, `instance` (bestätigter Name), `instanceId` und `after` (alle aktuellen IDs) senden. Auf `bound` und die passende Spur in `trackList` prüfen. Erst dann die nächste Instanz einrichten.

Die Bridge erhält die MCP-Listen vom lokalen Absender. Sie kann Revolt nicht selbst abfragen. `stored` bezeichnet die im Projekt hinterlegte Zuordnung bei passender FX-GUID. Nach einem Neustart vor jeder Klangänderung die aktuellen Namen und IDs erneut prüfen. Bei Abweichung keine automatische Neuzuweisung. Zum dauerhaften Erhalt das REAPER-Projekt speichern.

Phase-1-Projekte verwenden zur Ersterkennung LastMadeGUIDs, Namen der Spur und des Takes sowie Notenzahl. Neue Übernahmen speichern Item-GUIDs direkt am Vorschlag. Die erste Fassung unterstützt einzelne, unveränderte MIDI-Items mit explizitem Kanal und Programm und genau den drei GM-Startbefehlen. Keine automatische Änderung fremder Instrumente oder bestehender Presets.

Test im Skriptverzeichnis mit `lua tests/revolt.lua`.

## Phase 3 · Arrangement

Nach einem Neustart von Composition Studio steht in `state.json` die Angabe `phase=3`. Jede Spur liefert in `midiItems` die GUID, den Take-Namen, Start und Ende in Viertelnoten und die Anzahl der Noten des Takes. `regions` enthält die vorhandenen Projektregionen. Leere Listen kann der Studio-Encoder als leeres Objekt schreiben. Die bisherigen Befehle behalten Protokollversion 1.

Ein Arrangement gliedert ausdrücklich ausgewählte bestehende MIDI-Items an ihrer jetzigen Position. Für neue Musik zuerst die Komposition übernehmen, bei Bedarf Instrumente einrichten, dann die aktuellen GUIDs aus dem Status lesen. Der Auftrag nutzt denselben Dateieingang und dieselben Sitzungsprüfungen wie eine Komposition.

```json
{
  "protocol": 1,
  "command": "submit_arrangement",
  "mode": "proposal",
  "requestId": "<32 neue kleine Hexzeichen>",
  "session": "<session>",
  "projectId": "<projectId>",
  "targets": [
    {"trackGuid":"<trackList[].trackGuid>", "itemGuid":"<midiItems[].itemGuid>"}
  ],
  "sections": [
    {"name":"A", "startQN":0, "endQN":16},
    {"name":"B", "startQN":16, "endQN":32}
  ]
}
```

Positionen sind absolute Viertelnoten ab Projektbeginn. Das Beispiel teilt acht 4/4-Takte nach vier Takten. Für weitere Stimmen je ein Ziel ergänzen. Abschnitte müssen lückenlos aufeinanderfolgen und alle Ziel-Items vollständig umfassen. Es entstehen keine künstlichen Noten oder leeren Items vor dem Einsatz bzw. nach dem Ende einer Stimme. Obergrenzen sind 64 Abschnitte, 128 Ziele und 512 resultierende Items.

Bei `ready` zeigt das Studio die Vorschau. „Arrangement verwerfen“ meldet `discarded`. „Änderungen anwenden“ prüft bei gestopptem Transport Quellen und Regionen erneut. REAPER teilt die Items, benennt die Takes „Abschnitt · Spur“ und erstellt eine Region pro Abschnitt in einem Undo-Schritt. Im Ergebnis `applied` stehen `arrangement.items` mit neuen GUIDs und `arrangement.regions` mit IDs. Bei späterem Undo ist der aktuelle Status maßgeblich.

Gesperrte Items, mehrere Takes, wiederholte Quellen, Noten über Schnittgrenzen und überlappende Regionen werden abgewiesen. Die Quell-GUID bleibt am ersten Teil. Tempo, MIDI-Routing, FX, Mix und bestehende Regionen werden nicht umgeschrieben. Das Modul verschiebt oder dupliziert keine musikalischen Abschnitte.

Tests im Skriptverzeichnis mit `sh tests/check.sh` (Lua 5.4). Der Test arbeitet mit einem simulierten Projekt und temporären Dateien.

## Phase 4 · Mix Intelligence und Revolt MCP

Nach dem Neustart von Composition Studio zeigt `state.json` die Phase 4 und `mixCommands`. Die gemeinsame Messengine ist die in Composition Studio enthaltene Mix-Intelligence-Version. Für die Optimierung startet REAPER pro Auftrag einen lokalen Python-3-Prozess und dieser den installierten Revolt-Server mit `--mcp` über Standardein- und -ausgabe. Pfade dieser macOS-Installation sind `/usr/bin/python3` und `/Applications/RevoltPatchableSynth.app/Contents/MacOS/RevoltPatchableSynth`. Keine zusätzlichen Pakete, Netzwerkports oder API-Schlüssel. Die reine Messung benötigt keinen Python-Prozess.

### Auftrag

Wie bisher atomar als `request.json` veröffentlichen. Die Felder `protocol`, `session` und `projectId` aus dem frischen Status übernehmen. `requestId` ist eine neue UUID ohne Bindestriche in kleinen Hexzeichen. `expires` ist ein numerischer Unixzeitstempel 1 bis 60 Sekunden in der Zukunft. Das folgende Beispiel zeigt die zusätzlichen Felder für die acht 4/4-Takte von Abendlicht. Für jede gewünschte Spur die vier Identitätsfelder aus derselben Zeile von `trackList` kopieren.

```json
{
  "command": "optimize_mix",
  "mode": "proposal",
  "startQN": 0,
  "endQN": 32,
  "targets": [
    {"trackGuid":"<Spur 1>","fxGuid":"<FX 1>","instance":"CS Bass","instanceId":"<ID 1>"},
    {"trackGuid":"<Spur 2>","fxGuid":"<FX 2>","instance":"CS E-Piano","instanceId":"<ID 2>"},
    {"trackGuid":"<Spur 3>","fxGuid":"<FX 3>","instance":"CS Vibraphon","instanceId":"<ID 3>","protected":true}
  ]
}
```

- `analyze_mix` misst und berichtet ausschließlich. `optimize_mix` ermittelt danach einen Vorschlag für die stärkste korrigierbare Überdeckung. Geschützte Stimmen dienen ausschließlich als Referenz. Maximal eine Stimme wird je Auftrag verändert.
- Transport stoppen, Wiederholung deaktivieren und eine etwaige manuelle Mix-Intelligence-Sitzung schließen. 2 bis 16 gebundene, aktive, direkt zum Master geführte Stereo-Spuren, 3 bis 60 Sekunden. Die Messung startet hörbare Wiedergabe. Keine Solo-Schaltung, kein verändertes REAPER-Panorama, keine aktive Automation oder Sends an den Messspuren. Der Master enthält auch andere hörbare Spuren.
- `results/<requestId>.json` wird während des Auftrags aktualisiert. `before` und ggf. `after` enthalten 100-ms-Fensterzahl, Master- und Spurspitzen und RMS in dBFS, acht Bandenergien pro Spur, Konfliktwerte und EQ-Empfehlungen. Die Empfehlungen in `cuts` sind Diagnosewerte. Nur die in `plan` aufgeführten Revolt-Parameter werden nach Freigabe getestet. Keine weiteren MI-Cut-Effekte werden dauerhaft eingesetzt.
- Im Zustand `ready` erscheint die Vorschau im Studio für höchstens 165 Sekunden. „Testen und bei Verbesserung übernehmen“ erlaubt einen temporären MCP-Test und die Übernahme nur bei erfolgreicher Kontrollmessung. Es gibt keinen externen Freigabebefehl. „Mixauftrag abbrechen“ beendet den Vorgang. Während beider Durchläufe und der Freigabe das Projekt nicht umschalten oder bearbeiten.
- Anpassungen sind begrenzt auf 1 bis 2 dB Pegelabsenkung, gegebenenfalls 9 Prozent niedrigere Tiefpassfrequenz und 2 Prozentpunkte weniger Hall. Keine Anhebung, keine Änderungen an MIDI, Routing, Panorama oder Preset-Dateien. Der aktuelle Synth-Zustand bleibt bei Erfolg geladen. Zum dauerhaften Behalten das Projekt speichern.
- Der Vergleich nutzt die vorhandene Funktion `verify.compare`. Sie verlangt ausreichend gepaarte Fenster, weniger Überdeckung, einen positiven Gesamtscore, stabile Referenzspuren und zulässige Pegel. Das ist eine technische Prüfung und keine subjektive Hörbewertung.
- Endzustände sind u. a. `analyzed`, `unchanged`, `discarded`, `applied`, `restored`, `failed` und `rejected`. Bei `restore_failed`, `unconfirmed` oder `interrupted` das Protokoll `mix/<requestId>.done` und die tatsächlichen Parameter prüfen. Die Ausgangswerte stehen in `plan[].before`. Die Rücknahme überschreibt keine zwischenzeitlich anders eingestellten Werte. Ein Prozessabsturz oder Verbindungsverlust kann die Rücknahme verhindern. REAPER und Revolt haben getrennte Undo-Systeme.
- `mix/` enthält lokale Arbeitsdateien für die Übergabe zwischen Studio und MCP-Prozess. Nicht manuell bearbeiten und nur vertrauenswürdigen lokalen Prozessen Schreibzugriff erlauben. Tests mit `sh tests/check.sh` simulieren die Schreibvorgänge ohne Zugriff auf laufende Instrumente.

### Masterprüfung und erneute Messung

Jeder Analyse- oder Optimierungsauftrag hält in `masterReference` den Masterfader als linearen Wert, als Dezibel-Anzeige und als präzisen Textwert `exact` sowie den FX-Schaltzustand fest. Der Fader ist eine Einstellung, kein Messwert für die Signalspitze. Die Referenz bleibt für Originalmessung, Vorschau, MCP-Übergabe, Kontrollmessung und die Vergleichsentscheidung identisch. Bitte den Masterfader in dieser Zeit unverändert lassen. Für die Abhörlautstärke kann ein separater Monitorregler verwendet werden.

Bei einem Abbruch steht in `interruption` die Art der Änderung (`master_gain` oder `master_fx`), der aktuelle Masterzustand, die Phase, die Wiedergabeposition in Viertelnoten und der Zeitpunkt. Der Vergleich verwendet unverändert die exakten linearen Werte. Es gibt keine Toleranz, automatische Pegelnormalisierung oder Rückstellung des Masterfaders.

Nach einer Pegeländerung kann in der Studioansicht „Komposition“ die Schaltfläche „Mit aktuellem Masterpegel neu messen“ erscheinen. Sie erfordert einen gestoppten Transport, dasselbe Projekt, eine aktive Master-FX-Kette und zwei Sekunden stabile Pegelwerte. Nach einem Klangtest ist dafür eine bestätigte Rücknahme erforderlich. Bei fehlgeschlagener oder unbestätigter Rücknahme zunächst die tatsächlichen Instanzwerte und das Protokoll prüfen.

Der Neustart verwendet eine neue Auftrags-ID, dieselben Zielspuren und denselben Abschnitt. `retryOf` verweist auf den alten Auftrag. Die Messung beginnt von vorn. Ein neuer Klangvorschlag erfordert eine neue Freigabe. Frühere Aufträge ohne die neuen Diagnosefelder können wie gewohnt als neuer Auftrag erneut gestartet werden.

## Phase 5 · Lokaler MCP-Server für Codex

Der Server `composition-studio` (Version 5.0.0) verwendet die vorhandene lokale Phase-4-Bridge und das Dateiprotokoll 1. `cs_get_project.serverVersion` bezeichnet den MCP-Server, `phase` den Lua-Funktionsstand. Die Studio-App kann bei der Installation geöffnet bleiben. Der Server lauscht auf keinem Netzwerkport. Codex startet ihn als eigenen stdio-Prozess mit dem vorhandenen Python 3 auf diesem Mac. Die relativen Pfade setzen voraus, dass die Datei im Studio-Skriptordner verbleibt.

| Werkzeug | Funktion |
|---|---|
| `cs_get_project` | Aktuelles Projekt, Sitzung, Tempo, Regionen, Status und Serverversion |
| `cs_list_tracks` | Spur- und FX-GUIDs, gebundene Instanzen, MIDI-Items, Abschnitte und Notenzahlen |
| `cs_list_results` | Auftrags-IDs und Status des aktiven Projekts, neueste zuerst |
| `cs_get_result` | Vollständiges Ergebnis eines Auftrags inklusive Mixvergleich oder Arrangement-IDs |
| `cs_submit_composition` | Partitur-JSON als prüfbaren Vorschlag übergeben |
| `cs_submit_arrangement` | Gliederung nach Item-GUIDs und Viertelnoten als Vorschlag übergeben |
| `cs_ensure_instrument` | Auf ausdrücklichen Wunsch sofort eine Revolt-Instanz anlegen und die GM-Initialisierung stummschalten |
| `cs_bind_instance` | Überprüfte MCP-Zuordnung sofort im Projekt hinterlegen |
| `cs_analyze_mix` | Hörbare Messung mit temporären Mess-Effekten starten |
| `cs_optimize_mix` | Hörbare Messung und Klangvorschlag starten, manuelle Freigabe vor Änderungen |

### Benutzung

1. Composition Studio öffnen. Im neuen Codex-Chat zuerst `cs_get_project` und `cs_list_tracks` verwenden. Der Status darf höchstens fünf Sekunden alt sein. Vor schreibenden Aufträgen ist `idle` erforderlich.
2. Bei allen Bridge-Aufträgen exakt `projectId` und `session` aus dem Projektstatus übergeben. Neue IDs erzeugt der Server automatisch. Optional kann der Client eine eindeutige `requestId` aus 32 kleinen Hexzeichen vorgeben. Die ergänzenden Felder entsprechen den oben beschriebenen Aufträgen. Der Server setzt selbst Protokoll, Modus, Befehl, Tempoerhalt und Frist. Er übermittelt keine ungeprüften Bedienbefehle und bietet keinen Zugang zu Skriptausführung oder Freigabedateien.
3. Bei Revolt den aktuellen Zustand vorab über `rvps_status` feststellen. `cs_ensure_instrument` erfasst das Inventar selbst. Nach `awaiting_mcp` genau eine neue Instanz anhand ihrer ID bestimmen und bei Bedarf über `rvps_set_name` benennen. `cs_bind_instance` erhält die Ziel-GUIDs, proposalId, instance und instanceId. Der Server liest das neue Inventar selbst und die Bridge prüft die Differenz. Keine eigenen Felder `before` oder `after` übergeben.
4. Über `cs_get_result` mit der Auftrags-ID nachverfolgen. `submitted` ist noch keine Erfolgsbestätigung. Bei Zeitüberschreitung zuerst `cs_list_results` und den Projektzustand prüfen. Keine doppelte Übermittlung. Die Studio-Freigaben und die automatische Mix-Rücknahme bleiben maßgeblich.
5. Die MIDI-Liste liefert Item-Metadaten. Ab Phase 6 liefert `cs_read_midi` Einzelnoten. Transportbefehle und Rendering bleiben ausgenommen. Für Patch- und Presetbearbeitung bleibt der separate Revolt-Server zuständig.

### Installation und Prüfung

Die Registrierung ist benutzerweit in Codex hinterlegt. Bei einem bereits offenen Chat kann ein neuer Chat oder ein Neustart von Codex nötig sein. Die folgenden Befehle gelten für diese macOS-Installation. Nur bei fehlender Registrierung erneut hinzufügen.

```sh
codex mcp get composition-studio
codex mcp add composition-studio -- /usr/bin/python3 -IB "$HOME/Library/Application Support/REAPER/Scripts/Composition Studio/Composition Studio MCP.py"
```

Zum Entfernen ausschließlich dieses Eintrags dient `codex mcp remove composition-studio`. Die Lua-Bridge und Revolt bleiben verfügbar. Der Test `sh tests/check.sh` verwendet temporäre Projekt- und Bridge-Dateien. Die MCP-Tests prüfen den stdio-Dialog, die tatsächliche Lua-Vorschlagsverarbeitung mit simuliertem REAPER, Auftragsfelder, falsche Projektbindungen, ungültige IDs, doppelte Anfragen und den Ausschluss externer Freigaben.

## Phase 6 – MIDI lesen und Änderungen vorschlagen

Nach dem Neustart von Studio und Codex sollte `cs_get_project` die Serverversion `6.0.0`, `phase=6` und beide MIDI-Kommandos melden. Die bisherige Registrierung bleibt gültig. Zu den zehn Werkzeugen der Phase 5 kommen zwei hinzu. Das Modul `Codex MIDI.lua` liegt neben der Bridge.

1. Mit `cs_list_tracks` die Spur und das Item über `trackGuid` und `itemGuid` bestimmen. Für beide neuen Werkzeuge auch `projectId` und `session` übergeben.
2. `cs_read_midi` liefert bei Status `read` unter `detail` die Noten und Kanalereignisse des aktiven Quell-Takes, deren Anzahl, die Zahl der Text-/SysEx-Ereignisse und eine `revision`. Beide Listen verwenden denselben nullbasierten `offset` und je 128 Einträge pro Seite (maximal 512 per `limit`). Für Folgeseiten `nextOffset` als `offset` sowie die ursprüngliche `revision` mitsenden. Das Lesen ist auch bei offenem Vorschlag erlaubt. Leseergebnisse bleiben lokal unter `CompositionStudioBridge/results` gespeichert.
3. `cs_edit_midi` erwartet unter `targets` bis zu 32 verschiedene Items mit beiden GUIDs, exakter `revision` und `changes`. Maximal 1024 Operationen insgesamt. `update` benötigt den ursprünglichen Notenindex und geänderte Felder. `delete` benötigt nur den Index. `insert` benötigt `pitch`, `velocity`, `startQN` und `durationQN`. Zeitangaben sind absolute Projektpositionen beziehungsweise Dauern in Viertelnoten, gerundet auf MIDI-Ticks. Kanal 0–15 und `muted` sind optional, bei neuen Noten standardmäßig 0 und false. Studio zeigt Kanäle als 1–16. Jeder ursprüngliche Index darf nur einmal vorkommen.
4. Bei `ready` die Vorschau in Studio prüfen und verwerfen oder bei gestopptem Transport „Änderungen anwenden“ wählen. Vor dem Schreiben prüft Studio Projektstand und Revisionen erneut. Die Bearbeitung verändert die Original-Items in einem Undo-Schritt. Bei Schreib- oder Rücklesefehlern versucht Studio alle betroffenen Rohdaten wiederherzustellen und meldet unvollständige Rücknahmen. `cs_get_result` liefert nach Erfolg `applied` mit der Notenzahl pro Item unter `midi`. Nach Änderungen neu einlesen.

Bearbeitbar sind eigenständige, eingebettete MIDI-Items mit einem Take ohne Sperre, Quellversatz, Streckung, Kürzung oder Wiederholung. Notationsdaten, unsortierte oder mehrdeutige Noten sowie Überlappungen gleicher Tonhöhe auf demselben Kanal blockieren die Bearbeitung. Controller und andere Nicht-Noten-Ereignisse lassen sich in dieser Phase nicht bearbeiten.

## Phase 7 – MIDI-Controller

Server 7.0.0 ergänzt als 13. Werkzeug `cs_edit_cc`. Nach Neustart von Studio und Codex muss `cs_get_project` die Phase 7 und `edit_cc` in `midiCommands` melden. Die Registrierung bleibt gleich.

1. Mit `cs_list_tracks` das Item bestimmen und mit `cs_read_midi` den Stand lesen. In `detail.controllers` nur Ereignisse mit `status=176` und `data1` von 0 bis 119 bearbeiten. `data1` bezeichnet den Controller, `data2` den Wert. Andere Kanalereignisse belegen ebenfalls Indizes. Unbedingt das gelieferte Feld `index` verwenden, auch nach Filtern und Blättern.
2. `cs_edit_cc` erhält `projectId`, `session` und bis zu 32 Einträge in `targets`. Jedes Ziel enthält `trackGuid`, `itemGuid`, die gelesene `revision` und `changes`. Maximal 1024 Operationen pro Vorschlag.
3. `insert` braucht `controller` (0–119), `value` (0–127), `channel` (0–15) und `atQN` (absolute Viertelnotenposition im Projekt, vor dem Itemende). `muted` ist optional. `update` benötigt den ursprünglichen Index und nur die zu ändernden Felder. `delete` benötigt allein den Index. Jeder Index ist pro Ziel nur einmal zulässig. Beispiel für das Feld `changes` eines Items mit Beginn bei QN 16 und Ende bei QN 32 auf MIDI-Kanal 3

```json
[
  {"op":"insert","controller":11,"channel":2,"atQN":16,"value":95},
  {"op":"insert","controller":11,"channel":2,"atQN":20,"value":108},
  {"op":"insert","controller":11,"channel":2,"atQN":31.75,"value":95}
]
```

Der Server ergänzt keine Rückstellwerte. Controller können über das Itemende hinaus wirken. Bei Sustain deshalb auch die Freigabe und bei Expression den gewünschten Schlusswert einplanen. Neue Ereignisse mit identischem Kanal, Controller und Tick werden bei Kollision abgewiesen. Vorhandene Bézier-Daten folgen beim Verschieben dem Ereignis und werden beim Löschen mit entfernt. Kanalmodus 120–127, Programmwechsel, Pitch Bend, Aftertouch und SysEx sind keine Bearbeitungsziele.

Es gelten die Quell- und Freigabeprüfungen aus Phase 6. Erst „Änderungen anwenden“ schreibt in die Original-Items. Nach `applied` zeigt `midi[].controllerCount` die Anzahl aller Einträge der Controllerliste einschließlich anderer Kanalereignisse. Mit `cs_read_midi` erneut prüfen, bevor weitere Änderungen vorgeschlagen werden.

## Phase 8 – gemeinsamer EQ-Vorschlag

Server 8.0.0 stellt 14 Werkzeuge bereit. Nach dem Neustart von Studio und Codex muss `cs_get_project` die Phase 8 und `propose_eq` unter `mixCommands` melden. Die Registrierung bleibt gültig. `cs_optimize_mix` bleibt für die bisherige Revolt-Klangoptimierung verfügbar.

### Ablauf

1. Wiedergabe stoppen und Repeat ausschalten. Mit `cs_get_project` und `cs_list_tracks` das Projekt und die aktuellen Bindungen auslesen. Für `cs_propose_eq` gelten dieselben Eingabefelder wie für `cs_analyze_mix`. Neben `projectId`, `session`, `startQN` und `endQN` benötigt der Aufruf 2–16 Einträge in `targets`, jeweils mit `trackGuid`, `fxGuid`, `instance` und `instanceId`. Mindestens ein Ziel muss ungeschützt sein. Mit `protected=true` dient eine Spur nur als Referenz.
2. Messung A spielt den gewählten Bereich von 3–60 Sekunden ab. Der Master erfasst alle hörbaren Spuren im Projekt. Die Konfliktanalyse berücksichtigt die Ziele. MI Meter wird nach der Messung entfernt. Bei `unchanged` endet der Auftrag ohne Eingriff.
3. Bei `ready` zeigt Studio die gesamte Liste der zusätzlichen MI-Cut-Glockenfilter. Die tatsächlichen Testwerte stehen in `plan`. Die Rohdiagnose `before.cuts` kann davon abweichend einen breitbandigen Trim enthalten. Phase 8 setzt den Ausgangstrim immer auf 0 dB. Pro ungeschützter Spur wird höchstens eine wiederkehrende Überdeckung mit bis zu 3 dB Absenkung und Q 1 vorgeschlagen. Vorhandene EQs bleiben aktiv. Es gibt keinen externen Freigabebefehl.
4. Der Vorschlag läuft nach zehn Minuten ab. Nur „Testen und bei Verbesserung übernehmen“ startet B für alle angezeigten Filter gemeinsam. Die Messung läuft im selben Zeitbereich mit den angezeigten Werten. Änderungen an Projekt, Zuordnungen oder Master können die Freigabe beziehungsweise den Test abbrechen.
5. Die vorhandene A/B-Prüfung prüft zeitgleiche 100-ms-Fenster, Masterpegel, Spitzen, Referenzspuren, neue Überdeckungen und jede einzelne Zielabsenkung. Jede Korrektur muss im Zielband mindestens 0,2 dB Absenkung in der Auswertung erreichen. Der Gesamtwert muss nach Abzug der Pegelverluste positiv sein. Nur dann werden alle zusätzlichen Filter in einem REAPER-Undo-Schritt übernommen. Presets, Fader und MIDI-Zuweisungen bleiben unverändert.

### Ergebnis und Rücknahme

`cs_get_result` liefert zu derselben Auftrags-ID die Messungen `before` und `after`, den Vorschlag und je nach Prüffortschritt `eqCheck` mit Anzahl gepaarter Fenster, Pegelabgleich, Bandabsenkung, Spurverlust und Gesamtbewertung. Bei Ablehnung steht die Begründung in `reason`.

- `applied` bedeutet gemeinsame Übernahme. REAPER Undo nimmt sie als Gruppe zurück.
- `discarded` bedeutet Verwerfen vor dem Test. `failed` weist auf einen Fehler vor dem Test hin.
- `restored` bedeutet Rücknahme der temporären Filter, etwa bei Abbruch, Schließen von Studio während B oder fehlender Verbesserung.
- Bei `restore_failed` die in `remainingFX` gemeldeten GUIDs prüfen. Keine pauschale Löschung von MI Cut vornehmen, da ältere Filter zum Mix gehören können.

Der Schutz gilt für reguläre Abbrüche und abgefangene Fehler. Bei einem Absturz von REAPER kann die Aufräumroutine nicht laufen. Während des Tests keine Projektkopie mit temporären Effekten speichern.

## Phase 9 – adaptive EQ-Optimierung

Nach Neustart von Studio und Codex meldet `cs_get_project` die Phase 9, Serverversion 9.0.0 und `optimize_eq` unter `mixCommands`. Das 15. Werkzeug `cs_optimize_eq` übernimmt die Eingaben, Zeitgrenzen und Anforderungen von `cs_propose_eq`. Beide sind weiter getrennt verfügbar. Das neue Modul `Codex Adaptive EQ.lua` gehört neben `Codex Mix.lua`. Es berechnet Varianten und bewertet Ergebnisse ohne direkten REAPER-Zugriff.

### Eine Freigabe für die Testreihe

1. Wiedergabe stoppen, Repeat ausschalten und den Bereich sowie zwei bis 16 gebundene Spuren festlegen. Geschützte Referenzen sind möglich. Die Originalmessung A läuft einmal. Ohne ausreichenden Konflikt endet der Auftrag mit `unchanged`.
2. Im Zustand `ready` zeigt Studio die maximalen Absenkungen an. Die Freigabe gilt für die gesamte Reihe und läuft nach zehn Minuten ohne Klick ab. „Testen und nur bestätigten Sieger übernehmen“ startet die Tests. Die Varianten verändern weder die Frequenzen noch den Ausgangstrim. Es gibt keinen externen Freigabebefehl.
3. Studio testet 50 % und 100 % der vorgeschlagenen Absenkung in dB bei Q 1. Für Variante 3 bewertet es pro Band die Verringerung der Überdeckung abzüglich 30 % des positiven Spurpegelverlusts in dB. Bei einer nicht vorteilhaften halben Absenkung, die mindestens so gut wie die volle war, versucht es 25 %, sonst 75 %. Unzureichend gemessene Bänder zählen dabei nicht als verwertbar. Liegt der Spurverlust bei mindestens 65 % der Bandabsenkung des günstigeren Tests oder fehlen Banddaten, verwendet Studio Q 1,5, sonst Q 1.
4. Vor jeder neuen Variante entfernt Studio die Testfilter und prüft den Ausgangsmix. Alle Varianten werden gegen dieselbe Originalmessung bewertet. Reine Qualitätsablehnungen erlauben weitere Versuche. Sicherheitsfehler, geänderte Mastereinstellungen, unvollständige Messungen oder Abbruch beenden die Reihe mit Rücknahme.
5. Die bisherigen A/B-Schutzgrenzen bleiben aktiv. Zusätzlich muss der Gesamtwert mindestens 0,05 Punkte erreichen. Das ist eine interne Entscheidungsschwelle, keine dB-Angabe und kein statistischer Signifikanznachweis. Es gewinnt der höchste zulässige Wert, bei Gleichstand die frühere Variante. Nur wenn derselbe Filtersatz bei einer erneuten Messung alle Prüfungen einschließlich Mindestwert besteht, übernimmt Studio ihn als einen Undo-Schritt. Andernfalls bleibt der Ausgangsmix erhalten. Es gibt keinen ungeprüften Ersatzkandidaten.

Für 16 Sekunden Musik dauert die Freigabephase bis zu vier weitere Durchläufe zu je 16 Sekunden zuzüglich Vorlauf und Verarbeitung. Währenddessen keine Fader bewegen und den Testzustand nicht speichern.

### Ergebnisse

`cs_get_result` zeigt unter `limitPlan` die Freigabegrenzen und unter `plan` die aktuelle oder zuletzt geprüfte Einstellung. `variants` enthält pro abgeschlossenem Versuch den Filtersatz, Messwerte, `check`, Zulässigkeit und gegebenenfalls den Ablehnungsgrund. `bestIndex` bezeichnet den bislang besten zulässigen Kandidaten, `confirmation` die unabhängige Wiederholung. Ausschließlich `status=applied` mit `rollback=kept` bestätigt die Übernahme. Für Rücknahme und Fehler gelten die Hinweise aus Phase 8.

## Phase 10 – selektive adaptive EQ-Optimierung

Nach Neustart von Studio und Codex meldet `cs_get_project` die Phase 10, Serverversion 10.0.0 und `optimize_eq_selective` unter `mixCommands`. Das 16. Werkzeug `cs_optimize_eq_selective` verwendet dieselben Eingaben wie Phase 9. Die älteren EQ-Werkzeuge bleiben verfügbar.

Die Auswahl umfasst 2–16 gebundene Spuren. Mindestens eine muss für Änderungen freigegeben sein. Für „Abendlicht“ kann das Vibraphon mit `protected=true` als Referenz für Bass und E-Piano dienen. Alle Tests laufen im vollständigen Mix ohne Solo-Umschaltung. Vor dem Start Wiedergabe stoppen und Repeat ausschalten.

1. Studio misst das Original einmal. Es erkennt aktive, unverändert benannte MI-Cut-Instanzen mit Absenkung auf derselben Mittenfrequenz. In diesem Fall begrenzt es die zusätzliche Absenkung auf 75 % der Empfehlung. Fremde EQs und benachbarte Frequenzen erfasst diese Zusatzprüfung nicht. Die Vorschau zeigt die tatsächlichen Obergrenzen. Ohne manuelle Freigabe startet kein Filtertest.
2. Nach Freigabe testet Studio pro Zielband einzeln 50 % und 100 % der angezeigten Grenze mit Q 1. Alle übrigen Messspuren unterliegen währenddessen dem Referenzschutz. Zwischen den Tests entfernt Studio die Testfilter und prüft den Originalzustand.
3. Nur einzeln qualifizierte Einstellungen kommen in die Kombination. Ab zwei erfolgreichen Spuren testet Studio die jeweils besten Einzelfilter zusammen und danach mit 75 % ihrer Absenkung. Erreicht der gemessene Spurverlust mindestens 65 % der Bandabsenkung, erhält der betreffende Filter im Feinversuch Q 1,5, sonst Q 1.
4. Einzeltests bleiben auch bei erfolgreichen Kombinationen im Wettbewerb. Bei gleichem Ergebnis gewinnt der kleinere Filtersatz. Die Mindestbewertung von 0,05 Punkten und sämtliche bisherigen Schutzgrenzen gelten einschließlich der separaten Bestätigungsmessung. Nur der bestätigte Gewinner wird in einem Undo-Schritt übernommen. Kein Ersatzkandidat bei gescheiterter Bestätigung.

Für drei ungeschützte Zielbänder ergeben sich einschließlich Original und Bestätigung maximal zehn Durchläufe. Bei zwei Zielbändern sind es maximal acht. Für die Laufzeit ist jeweils der gewählte Bereich zuzüglich Vorlauf und Verarbeitung anzusetzen.

`cs_get_result` liefert die Vorschaugrenzen unter `limitPlan`, den Testplan unter `trials` und die Messungen unter `variants`. Die Stufen heißen `single`, `combined`, `refined` und `confirmation`. Die Qualitätsprüfung sammelt mehrere Ablehnungsgründe unter `check.reasons`. Sicherheitsfehler beenden die Suche sofort. Der Status `applied` zusammen mit `rollback=kept` bestätigt die Übernahme. Bei `restore_failed` die aufgeführten FX-GUIDs prüfen.


## Phase 11 · Instrumente

`state.json` meldet `instrumentCommands`. `list_instruments` nutzt `mode=read` und akzeptiert `filter`, `offset` und `limit`. `propose_instrument_setup` nutzt `mode=proposal` und erwartet `startQN`, `endQN`, `hits` (1–4000) und `targets` (1–2). Beide Aufträge brauchen die aktuelle Sitzung, Projekt-ID und Ablaufzeit. Die Übernahme erfolgt in Studio. `instrumentSetup` im Ergebnis enthält die GUIDs und Notenzahlen der neuen Spuren. [Profile, Felder und Ablauf](docs/PHASE-11-INSTRUMENTE.md)
