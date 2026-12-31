## Instrumentenverwaltung · Phase 11

Der Entwicklungsbranch `codex/phase-11` erweitert den Codex-Workflow um Live-FX-Inventar und freigabepflichtige Drum-Instrumentenvorschläge. [Profile, Ablauf und Prüfstand](docs/PHASE-11-INSTRUMENTE.md)

# Composition Studio

Composition Studio ist die KI-Kompositions- und Bearbeitungsebene direkt in REAPER.

**Entwicklung:** Die bearbeitbaren Quellen liegen nach Verantwortlichkeiten in
`src/`; `python tools/build_studio.py` erzeugt weiterhin dieselben eigenständigen
Lua-Dateien für Studio und Installation. [Modulgrenzen, Build und Prüfungen](docs/MODULARIZATION-DEVELOPMENT.md).

## Composition Studio 1.9-test6

Der Tab **Event Modulation** erfasst die Instrumente und Effekte der gewählten Spur. Er zeigt Parameterwerte und sortiert Empfehlungen passend zur Ereignisquelle. Die freie Parameterwahl bleibt im selben Tab verfügbar.

Eine Echtzeitverknüpfung verbindet den Modulator per REAPER-Parameterlink mit dem Ziel. **Absolutwert** und **Modulation auf null setzen** wirken direkt. **Deaktivieren** stellt den Grundwert wieder her und gibt den Pluginregler frei. Eigene Verknüpfungen lassen sich wieder aktivieren oder entfernen.

[Native Prüfungen und Messbedingungen](PROJECT_STATE.md).

**Neu ab 1.4.2:** Wahl der [Platzierung neuer MIDI-Spuren](docs/TRACK-PLACEMENT.md) beim Anwenden, über einen eigenen Dialog ohne Scrollen.

**Neu ab 1.4.0 – Diagnose:** Antwort- und Denktokens getrennt ausweisen, verfügbare sichtbare Teilantworten bei Tokenabbruch erhalten und nach Neustart wiederherstellen. [Felder und Grenzen](docs/TOKEN-DIAGNOSTICS.md).

**Neu ab 1.4.0 – kompaktes Musikformat:** kompakte Musikeingabe und Figurenreferenzen für die Ausgabe, ohne Taktgruppen-Zerlegung oder zusätzliche KI-Übersetzung. [Format und Offline-Nachweise](docs/COMPACT-MUSIC-TRANSPORT.md).

**Neu ab 1.3.0:** vollständigen Track mit begrenzten KI-Aufrufen und gesicherten Zwischenständen bearbeiten. [Ablauf und Kostengrenzen](docs/WHOLE-TRACK-WORKFLOW.md).

**Neu ab 1.2.0:** projektbezogene musikalische
Entscheidungen merken, Werkzusammenhang analysieren und einen ersten Song-Aufbau
als gesicherten Vorschlag erzeugen. [Befehle, Umfang und Grenzen](docs/MUSIC-WORKSPACE.md).
Installation über **Studio-Menü → Update**, anschließend Studio neu starten.

**Langfristige Architektur-Zielsetzung (05.11.2026):** [Modularer, später für REAPER, MuseScore und Maestro nutzbarer Kompositionskern](docs/MODULAR-ARCHITECTURE-VISION.md). Quellmodularisierung, Projektgedächtnis und erster begrenzter Song-Aufbau umgesetzt; weitere musikalische Fähigkeiten folgen schrittweise. Die laufende Notationsentwicklung bleibt getrennt.


Aktueller Stand: **1.5-test1 · 26.11.2026 · TESTFASSUNG**. Angedockte Kompaktansicht und helle, skalierbare Studioansicht mit gemeinsamem Chat und gespeichertem Fensterrahmen. Verfügbar über **Studio-Menü → Update**. Die native REAPER-Abnahme bei 150 % Windows-Skalierung steht aus. [Prüfnachweise und Projektstand](PROJECT_STATE.md).

Update: **Studio-Menü → Update**, anschließend Studio neu starten. Der bestehende Updater sichert die vorherige Skriptdatei. Einstellungen und Projektdaten werden nicht migriert; der REAPER-Sitzungszustand bleibt teilweise gemeinsam.

Denkaufwand im Hauptfenster: **Kurz / Mittel / Hoch / Automatisch**, mit **Mittel** als Voreinstellung. Die Auswahl wird dauerhaft gespeichert und gilt für die KI-Aufrufe des Auftrags einschließlich Konzeption und Komposition. Während eines laufenden Auftrags ist sie gesperrt. Automatisch sendet keine Denksteuerung und verwendet die Modellvorgabe.

OpenAI erhält `reasoning.effort`, Anthropic `output_config.effort`, Gemini 3 `generationConfig.thinkingConfig.thinkingLevel` (jeweils low/medium/high). Gemini 2.5 Pro ist als Altmodell mit eingeschränktem Zugang gekennzeichnet (Google gewährt Zugang nur bisherigen Nutzern). Es verwendet stattdessen die appseitig zugeordneten Denkbudgets 2048/8192/24576 Tokens; das Hauptfenster weist darauf hin. Diagnose und Kommunikationsprotokoll enthalten die Auswahl und die tatsächlich gesendeten Parameter. Diese dokumentieren die Anforderung, nicht eine garantierte Qualität oder Tokenzahl.

Die langfristige Zielsetzung des Notationsmoduls ist in [NOTATION-MODULE.md](NOTATION-MODULE.md) dokumentiert.

Die bestehende Updatefunktion bleibt der normale Installationsweg: **Studio-Menü → Update**.

**Testfreigabe 1.1.10 – Google Gemini 4 Argon.** Unter Google erscheint jetzt Gemini 4 Argon (`gemini-4-argon`) als erstes Hauptmodell. Die drei Denkstufen und die bestehende dynamische Modellsuche bleiben erhalten; vorhandene Einstellungen werden nicht verändert. Argon erfordert Googles kostenpflichtigen API-Zugang und ist **nicht** im kostenlosen Gemini-API-Kontingent enthalten. Kostenschätzung 2/10 USD je Million Input-/Output-Tokens bis 30.11.2026, danach 4/20 USD. Automatisierte Modellauswahl-, Denkmodus-, Layout-, Notations- und Offline-Installationstests bestanden; ein Live-Aufruf bei Google und die Gesamtprüfung in einer laufenden REAPER-Instanz stehen noch aus. Veröffentlicht auf `main`; Installation über **Studio-Menü → Update**.

**Testfreigabe 1.1.9 – kompakte Modellauswahl.** OpenAI, Anthropic und Google stehen fest oberhalb der Modellliste. Standardmäßig erscheinen die bisherigen Hauptmodelle sowie ein gegebenenfalls abweichendes gespeichertes Modell. Der vollständige Katalog mit Suche ist optional; Öffnen startet keine Netzwerkabfrage. Bestehende Einstellungen bleiben erhalten. Veröffentlicht mit [PR #10](https://github.com/wibem1/Composition-Studio/pull/10); Installation über **Studio-Menü → Update**. [Prüfungen und Grenzen](docs/RELEASE-1.1.9.md).

### Testfreigabe v1.1.8 – Arrangement, Notenansicht und Piano-Roll

**Studio-Menü → Update** lädt Version **1.1.8** aus `main`. Die bereits vorhandene Integration aus PR #9 verbindet die drei Arbeitsbereiche mit demselben Composition Studio. Beispiele: `Analysiere die sichtbare Partitur`, `Analysiere den Piano-Roll`, `Verbessere die markierten Noten`, `Ergänze eine neue Cellostimme zur Partitur`.

Markierte Noten bleiben das genaue Bearbeitungsziel; weitere sichtbare Stimmen werden als separater, schreibgeschützter KI-Referenzkontext übergeben (Auswahlzeitraum ±2 QN, maximal 160 Referenznoten; Kürzung wird gekennzeichnet). Der Gesamteditor-Kontext ist auf 2500 Noten begrenzt. Direkte KI-Änderungen sind weiterhin auf **Tonhöhe und Velocity** beschränkt und benötigen `Änderungen anwenden`. Rhythmische Varianten werden separat erzeugt. Fortsetzung einzelner markierter Noten ist nicht freigegeben; hierfür ganze Arrangement-Items oder ausdrücklich den Editor als Quelle wählen. Analyse-Folgeaufträge erhalten den gespeicherten Auswahlbereich und Referenzschutz.

`Zeige Piano-Roll` schaltet die native Ansicht um. `Zeige Partitur` nutzt zusätzlich den bisherigen separat in REAPER registrierten Vier-Takte-Notations-Shortcut; dessen Fehlen wird gemeldet. Kein automatischer Ansichtswechsel nach musikalischen Änderungen.

**Prüfung:** Lua-5.4-Syntax, alle drei Lua-Tests und alle neun vorhandenen Python-Testsuiten bestanden, darunter 64 Dear-ImGui-Layouts, gespeicherte Analysebereiche sowie Update 1.1.7 → 1.1.8 mit bytegenauer Rücksicherung. **Keine realen REAPER-/Live-KI-Tests**, kein bestätigter SAFE-Status. Erst mit gesicherter Projektkopie einsetzen. Einstellungen, API-Schlüssel und vorhandene Projekte werden durch das Update nicht zurückgesetzt; ein realer Update-/Neustarttest in REAPER bleibt offen.

[Freigabe, Testmatrix und Wiederherstellung von 1.1.7](docs/RELEASE-1.1.8.md).

### Testfreigabe v1.1.7 – Notenauswahl im REAPER-Editor

Die bestehende Updatefunktion lädt v1.1.7 direkt vom Branch `main`. Die Version ergänzt die Übernahme markierter MIDI-Noten aus dem nativen Noteneditor (auch aus mehreren editierbaren Spuren), den präzisen Analysekontext und die bestätigungspflichtige Transposition sowie KI-Überarbeitung markierter Noten. Die direkte KI-Überarbeitung ist **auf Tonhöhe und Velocity begrenzt**: keine Änderung an Notenlängen, Einsätzen, Controllerdaten oder unmarkierten Noten. Gespeicherte Vorschläge werden erst über `Änderungen anwenden` übernommen und sind per REAPER Undo rückgängig zu machen.

**Testfreigabe, keine bestätigte Produktreife:** Automatisierte Lua-5.4-/Mocktests bestanden. Die tatsächliche Funktion mit der mehrspurigen REAPER-Notenansicht und echten KI-Antworten ist noch nicht praktisch nachgewiesen. Für den ersten Einsatz **Projektkopie sichern**, dann mit einem kleinen markierten MIDI-Abschnitt testen. Bestehende Projekte, API-Schlüssel und Einstellungen werden beim Update nicht absichtlich zurückgesetzt; die bisherige Skriptdatei wird vom Updater gesichert. Eine vollständige Datenmigrations-/Kompatibilitätsprüfung in REAPER steht noch aus.



## Gemeinsamer Workflow-Kern 1.0.0

Analyse → Überarbeitung, gespeicherte Vorschläge mit Originalprüfung, Ergebnisverlauf, optionale Übergangstakte und dynamische Modellkataloge. Installation und Grenzen: [INSTALLATION-1.1.0.md](INSTALLATION-1.1.0.md). Über Studio-Menü → Update verfügbar; praktischer Test steht aus.

### Korrektur 1.1.1

Behebt einen Startabbruch nach dem Update auf 1.1.0: Der Verlauf verwendet jetzt eine dauerhaft im Projekt gespeicherte Kennung über native REAPER-Funktionen. Ein nicht lesbarer Verlauf lässt Oberfläche und Updatefunktion erreichbar. Künftige Updates stellen bei einem unmittelbaren Startfehler die vorherige Skriptdatei wieder her. Die Schutzfunktion gilt für Updates, die von 1.1.1 aus gestartet werden.

Falls 1.1.0 nicht mehr startet: [Composition Studio Repair.lua](Composition%20Studio%20Repair.lua) einmal über REAPERs Aktionsliste laden und ausführen. Es stellt die beim Update gespeicherte vorherige Fassung wieder her. Danach Studio öffnen und über das Menü auf 1.1.1 aktualisieren. Projekte und Ergebnisdateien werden dabei nicht verändert.

### Layoutkorrektur 1.1.2

Kompakter Aufbau mit Modell- und Denkauswahl über dem Chat. Eingabefeld und die vier unteren Schaltflächen behalten ihren Platz, auch bei großer Schrift. Lange Modellnamen werden passend gekürzt; Meldungen, Kosten, gespeicherte Ergebnisse und die Aktionen Anwenden/Überarbeiten liegen im scrollbaren Gesprächsbereich. Die Übergangsoption steht im Studio-Menü.

Prüfung: tools/test_layout.py führt den ausgelieferten Lua-Oberflächencode gegen Dear ImGui aus (48 Kombinationen aus Fenstergröße, Schriftgröße und Ergebniszustand). REAPER-spezifische Aufrufe werden ersetzt; dies ist kein Test in einem laufenden REAPER.

### REAPER: Textsteuerung 1.1.3

REAPER behält seine eigenständige, schmale Oberfläche. Musikalische Funktionen werden im vorhandenen Auftragsfeld formuliert. Keine zusätzlichen Funktionsseiten, kein größeres Fenster, keine Übergangs-Menüpunkte und kein gesonderter Überarbeiten-Button. Modell und Denkaufwand bleiben direkt auswählbar; Einstellungen, Export, Diagnose und Update stehen im Studio-Menü. Der gemeinsame Workflow-Kern bleibt unverändert.

Beispiele:

- „Verlängere um 16 Takte.“ Der bisherige Schluss bleibt erhalten.
- „Verlängere um 16 Takte und gestalte die letzten zwei Takte neu.“ Zwei Übergangstakte plus 16 neue Takte.
- „Ergänze eine weitere Cellostimme.“ Die ausgewählten Items oder Spuren liefern den Kontext.
- „Analysiere die Komposition.“
- „Überarbeite anhand der letzten Analyse und behalte die schlichte Begleitung.“ Verwendet die zuletzt geladene oder gespeicherte Analyse; die Originalprüfung bleibt wirksam.
- „Interpretiere die Auswahl für SWAM.“

Andere freie Formulierungen werden vom KI-Controller eingeordnet. Unklare Übergangslängen werden nachgefragt. Die technischen Grenzen für Übergänge (2/3/4 Takte und keine überspannten Noten) bleiben bestehen. Erzeugte Musik wird als Vorschlag gesichert und erst über „Änderungen anwenden“ übernommen. Die normale Updatefunktion installiert 1.1.3.

Geprüft: echte Lua-Parser und Auftrags-/Antwortpfade ohne Anbieteraufruf, Analyse nach erneutem Laden, Vorschlagsablauf, 48 Größen-/Schriftkombinationen gegen Dear ImGui. Kein praktischer Test in einem laufenden REAPER.

### Update-Rückmeldung 1.1.4

Der Updateklick wird bei einem laufenden Auftrag nicht mehr still ignoriert. Während des Downloads erscheint eine kurze Meldung außerhalb des scrollbaren Chats. Fehler und „Bereits aktuell“ werden ausdrücklich in einem Dialog gemeldet. Der Download verwendet zunächst die direkte Skriptadresse und bei Fehlern die GitHub-API; beide Wege haben begrenzte Wartezeiten.

Wenn das vorhandene Studio-Menü nicht reagiert: Studio schließen, [Composition-Studio-Update.lua](Composition-Studio-Update.lua) herunterladen, in REAPER über Aktionen → Aktionsliste anzeigen → ReaScript: Laden laden und einmal ausführen. Danach Composition Studio erneut öffnen. Der Updater benötigt kein ReaImGui, verwendet die bereits registrierte Studio-Datei, prüft Download und Lua-Syntax und sichert die vorherige Fassung als .backup. Er startet keinen KI-Aufruf und verändert keine Projektdateien.

Der eigenständige Updater wird mit tools/build_update_helper.py aus dem aktuellen Transport- und Installationscode erzeugt. Geprüft sind Installation, Ersatzadresse, Fehler, Abbruch, fehlender Zielpfad und Rückkehr bei fehlgeschlagenem Dateiaustausch, mit simulierten Windows-/Unix-Prozessen und echten temporären Dateien. Layoutprüfung: 64 Varianten einschließlich laufendem Update.

### macOS-Update und Offline-Installation 1.1.5

Der Unix-Download startet jetzt eine vorbereitete .sh-Datei über /bin/sh statt eines mehrfach verschachtelt quotierten Befehls mit -c. Die einfachen Argumente an ExecProcess werden von den Shell-Befehlen innerhalb der Datei getrennt.

Für die Wiederherstellung ohne Download aus REAPER: Studio schließen, [Composition-Studio-Offline-Install.lua](Composition-Studio-Offline-Install.lua) im Browser herunterladen, in REAPER über die Aktionsliste laden und ausführen. Danach Studio erneut öffnen. Dieser Installer enthält die vollständige Version 1.1.5. Er benötigt weder Netzwerk, externe Prozesse noch ReaImGui und installiert in die bereits registrierte Skriptdatei; vorherige Fassung als .backup.

Erzeugung mit tools/build_offline_installer.py. Tests installieren die enthaltenen Bytes ausgehend von vier bisherigen Versionen, mit ausschließlich GetExtState/SetExtState/ShowMessageBox als verfügbaren REAPER-Aufrufen. Bei Schreibfehlern, fehlgeschlagenem Austausch, beschädigtem Inhalt oder unbekanntem Ziel bleibt die ursprüngliche Datei erhalten.

### Modellabfrage auf macOS 1.1.6

Auch die dynamische Modellliste startet curl jetzt über eine vorbereitete Shell-Datei mit einfachem ExecProcess-Aufruf. Update und Modellabfrage teilen sich denselben Unix-Starter. Fortschritt und Ergebnis sind im Modellmenü sichtbar; ausdrücklich angeforderte Aktualisierungen melden Fehler direkt. Fehlende Schlüssel, Startfehler, Zeitlimit und nicht lesbare Antworten lassen die bisherige Liste erhalten. Temporäre Schlüsseldateien werden auch bei Fehlern entfernt.

Die Modellliste bezieht sich auf den aktuell gewählten Anbieter. Modellmenü öffnen → „Verfügbare Modelle aktualisieren“. Andere Anbieter lassen sich über deren Einträge wählen und anschließend ebenfalls aktualisieren.

Prüfung: tools/test_model_transport.py führt den tatsächlichen Lua-Abfragecode mit curl und einem lokalen HTTP-Testserver aus: alle drei Anbieter, fünf Antwortseiten, Authentifizierungsheader, neue Modellkennungen, Filter, Cache sowie Fehlerfälle. Die äußeren ExecProcess-Argumente bestehen nur aus /bin/sh und einem Dateipfad; kein verschachtelter Shell-Befehl. Echte Anbieterschlüssel werden nicht benötigt; kein praktischer REAPER-Test auf macOS.

## Codex-Bridge und Entwicklungsdokumentation

Der Entwicklungsbranch `codex/phase-10` enthält den Quellstand der Codex-Bridge für Composition Studio 1.9-test7. Registrierung und Voraussetzungen stehen in der [Bridge-Dokumentation](Codex%20Bridge.md). Die automatisierte Prüfung läuft mit `sh tests/check.sh`.

[Status](STATUS.md) · [Änderungsverlauf](CHANGELOG.md) · [Roadmap](ROADMAP.md) · [Architektur](ARCHITECTURE.md) · [Entwicklungsprotokoll](DEVELOPMENT_LOG.md)
