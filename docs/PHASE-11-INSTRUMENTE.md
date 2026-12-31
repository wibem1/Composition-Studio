# Phase 11 · Instrumentenverwaltung und Drum-Pilot

Entwicklungsbranch `codex/phase-11`, ausgehend von Phase 10 (`c914a2d`). Protokoll 1 bleibt gültig. Phase 11 ist ein Entwicklungsstand.

## Implementiert

- `cs_list_instruments` meldet versionierte Profile, gebundene Spuren und vorhandene FX-Instanzen. Der Live-FX-Katalog liefert Name und Kennung und lässt sich filtern und seitenweise lesen.
- `cs_propose_instrument_setup` bietet ein oder zwei neue Instrumentenspuren mit derselben semantischen Performance an. Ein Schlag enthält Rolle, Artikulation, absolute Projekt-QN, Dauer in QN und Velocity. Der zweite Klangerzeuger kann für den A/B-Vergleich stumm erstellt werden.
- Ein Instrumentenprofil beschreibt FX-Identität und Einrichtungsweg. Ein Mapping-Profil beschreibt die Belegung eines konkreten Kits. Es referenziert eine bestimmte Instrumentenprofil-Version. Die Projektbindung enthält die Profilkopien und GUIDs. Sie liegt als `P_EXT:CompositionStudioInstrumentV1` auf der Spur, sodass REAPER-Projekt, FX, MIDI und Bindung gemeinsam gespeichert und rückgängig gemacht werden.
- Profile können eine neue FX-Instanz mit Standardzustand, ein REAPER-FX-Preset oder eine eindeutig bezeichnete vorhandene FX-Instanz als Quelle verwenden. Das Kopieren erfasst den FX-Zustand und erzeugt eine eigene Instanz auf der neuen Spur.
- Der bestehende Studio-Dialog zeigt Instrument, Kit, Schlagzahl, Artikulationsbelegung, Velocity-Spanne und einen Auszug der Schlagliste. Der Vorschlag wird erst im Studio übernommen. Studio prüft Profilversionen und FX-Identität erneut, validiert die Tempo-Map, konvertiert QN zu PPQ, liest die MIDI-Daten zurück und räumt bei einem Schreibfehler die angelegten Spuren auf.
- RVPS behält seine eigenen Befehle und Bindungsdaten. Der Patch- und MCP-Zuordnungsweg läuft weiter über `Codex Revolt.lua`. Phase-11-Vorschläge zählen nicht als Quellen für den RVPS-Weg.

## Verwendung

Für einen Entwicklungsstart liegen Hauptskript, vorhandene Codex-Module, `Codex Instruments.lua` und der Ordner `InstrumentProfiles/` im selben Skriptverzeichnis. Der MCP-Server erwartet `Composition Studio MCP.py` in einem App-Unterverzeichnis unter `Scripts`, z. B. `Scripts/Composition Studio/Composition Studio MCP.py`. Von dort leitet er den REAPER-Ressourcenpfad ab. `cs_get_project` muss `phase=11` und beide `instrumentCommands` melden.

1. `cs_get_project` lesen. Mit `cs_list_instruments` Profile und bei Bedarf Track-/FX-GUID einer Kit-Quelle ermitteln.
2. `cs_propose_instrument_setup` mit einem QN-Bereich, `hits` und ein oder zwei `targets` senden. Jeder Target benennt `instrument` und `mapping` als `{"id":"…","version":1}`. Mit `source: {"trackGuid":"…","fxGuid":"…"}` wird eine vorhandene Instanz kopiert. Für A/B kann ein Target `muted:true` setzen.
3. Vorschau in Composition Studio lesen. „Änderungen anwenden“ legt die Spuren an. Ein REAPER-Undo nimmt die gesamte Einrichtung zurück. Nach dem Speichern überlebt die Bindung das Wiederöffnen.

Zusätzliche Profile liegen als JSON im REAPER-Ressourcenordner `CompositionStudioInstrumentProfiles/`. Erforderlich sind `schemaVersion: 1`, `id`, `version`, `name` und `kind`. Die mitgelieferten Dateien zeigen die Felder für die FX-Kennung sowie die Zuordnung `roles → Rolle → Artikulation → {pitch, channel}`. MIDI-Kanäle im Profil beginnen bei 1. Neue Belegung oder Einrichtung erhalten eine neue Profilversion. Eine doppelt definierte ID-Version ist mehrdeutig. Die Plug-in-Liste erkennt die FX-Identität. Sie kann die geladenen Samples und das interne Kit-Mapping nicht prüfen.

| Instrument | Mitgelieferte Konfiguration |
|---|---|
| EZdrummer 3 VST3 | Main Room mit Standard-MIDI-Mapping. Neu instanziieren oder eine vorhandene Instanz mit passendem Mapping kopieren. [Toontrack MIDI Mapping Layout](https://cdn.toontrack.com/app/uploads/pdf/EZD3_standard_layout.pdf#page=1) |
| Battery 4 VST3 | Ein vorhandenes, geladenes Kit als Quelle wählen. Das mitgelieferte Mapping setzt bewusst zugewiesene Zellen voraus. Die Zellen für Kick, Snare, geschlossene/offene Hi-Hat, tiefe/hohe Tom und Crash erhalten die Noten 36, 38, 42, 46, 45, 50 und 49. Für eine andere Belegung ein eigenes Mapping speichern. [Native Instruments · Zell-Tastenbereich](https://support.native-instruments.com/support/solutions/articles/69000879955-battery-changing-the-key-range-of-a-cell) |
| Microtonic VST3 | Kandidatenprofil für einen vorhandenen FX-Zustand. Rollen für die acht Drum-Kanäle hängen vom Patch und MIDI-Modus ab. [Microtonic User Guide](https://cdn.soniccharge.com/public/Microtonic%20User%20Guide.pdf?dl=20240206T092829&inline=#page=33) |

## Getestet

- `sh tests/check.sh` prüft die vorhandenen Phase-10-Pfade sowie Phase-11-Discovery, Profilauflösung, fehlende Artikulationen, mehrdeutige Katalogtreffer, Pflicht zur eingerichteten Battery-Quelle, Vorschau und Ablehnung einer geänderten Tempo-Map.
- Native Prüfung in REAPER 7.86 auf Intel-macOS. VST3-Instanziierung und tatsächliche Instanzkennungen für EZdrummer 3, Battery 4 und Microtonic erhoben. Die separate Pilotkopie enthält je 90 Schläge mit gleicher QN-Position, Dauer und Velocity und kitabhängigen Tom-Noten. Die ursprünglichen Spurzustände einschließlich aller drei RVPS-Spuren blieben in der Host-Rücklesung bytegleich. Die beiden FX besitzen unterschiedliche GUIDs.
- Ein separater Tempotest wechselte bei QN 4 von 120 auf 90 BPM. Vor und nach dem Wechsel lagen die zurückgelesenen MIDI-Einsätze und Notenenden jeweils weniger als 1 ms von der Tempo-Map-Vorgabe entfernt. Die beiden Tempo-Marker blieben auch nach Undo erhalten.
- Die native Probe deckte auf, dass REAPER die ursprüngliche Bindung im Project ExtState beim Undo stehen ließ. Nach dem Wechsel zur spurgebundenen `P_EXT`-Speicherung entfernte Undo die Bindung mit der Spur. Redo und Wiederöffnen stellten sie wieder her.
- EZdrummer erzeugte Audio aus der MIDI-Passage. Im isolierten Artikulationstest lieferten alle sieben gemappten Rollen bei Velocity 52 und 100 jeweils ein Signal. Die gemessenen Peak-Differenzen lagen zwischen 6,3 und 13,8 dB über diese sieben Rollen. Battery 4 war instanzierbar und sein Zustand ließ sich unabhängig kopieren. Die neue Battery-Instanz ohne geladenes Kit blieb im isolierten Render stumm. REAPER akzeptierte eine lokale `.nbkt`-Datei nicht als FX-Preset. Microtonic lieferte Audio mit dem vorhandenen Preset; seine internen Pattern und Pad-Rollen sind noch separat zu prüfen.

## Nachprüfung · Battery 4 Soulesque Kit

Das lokal installierte **Soulesque Kit** aus der Battery 4 Factory Library wurde als VST3-Zustand geladen, von REAPER gespeichert und in der separaten A/B-Projektkopie hinterlegt. Die Key Ranges im Kit-Zustand haben für die folgenden Zellen denselben unteren und oberen MIDI-Wert. Das hat das eigene Mapping-Profil `battery4-soulesque@1` ergeben. Der ältere Eintrag `battery4-configured-kit@1` gilt weiterhin für explizit zugewiesene Zellen.

| Rolle | Battery-Zelle | MIDI-Note |
|---|---|---:|
| Kick | Kick Soulesque 1 | 36 |
| Snare | Snare Soulesque 1 | 40 |
| Hi-Hat geschlossen | ClosedHH Soulesque 1 | 44 |
| Hi-Hat offen | OpenHH Soulesque 1 | 46 |
| Tiefe Tom | Tom Soulesque 1 | 53 |
| Hohe Tom | Tom Soulesque 2 | 55 |
| Crash | Crash Soulesque 1 | 47 |

Alle 90 Schläge der beiden Spuren stimmen in Start- und Dauerticks sowie Velocity exakt überein. Verglichen wurde die normalisierte Liste dieser drei Werte aus den REAPER-MIDI-Ereignissen. Die ursprünglichen Spuren und die EZdrummer-Spur wurden bei dieser Modell- und MIDI-Aktualisierung bytegleich übernommen.

Ein Abgleich der Sample-Referenzen mit der lokalen Factory Library ergab **48 von 48 vorhandene, lesbare WAV-Dateien**, einschließlich der sieben für den A/B-Test gemappten Zellen. Im Sample-Ordner der Factory Library lagen insgesamt 12.434 WAV-Dateien. Die Prüfung belegt den Dateibestand. Ob Battery beim Wiederherstellen des VST3-Zustands die relativen Pfade korrekt auflöst, ist offen.

Zwei getrennte Offline-Exporte derselben A/B-Kopie dauerten jeweils 17 Sekunden bei 44,1 kHz, Stereo und 24 Bit PCM. EZdrummer erreichte rund −9,8 dBFS Peak. Alle PCM-Samples der Battery-Datei waren null. Auch ein getrennter MIDI-Sweep mit dem gespeicherten Kit-Zustand und ein Offline-Versuch mit einem eingebetteten Battery-Hostzustand blieben stumm. Damit sind die Zellbelegung und Vergleichsdaten geprüft. Die hörbare Kit-Wiedergabe ist offen. Die Ursache des stummen Battery-Renderings ist unbestätigt.

## Offen

- Die Battery-Spur mit Soulesque bleibt in der A/B-Kopie stummgeschaltet. Für die Hörabnahme das Kit in der Battery-Oberfläche aus der Factory Library laden, einen hörbaren Zelltest ausführen und den Projektzustand speichern. Danach können die beiden Stems mit derselben Performance erneut exportiert werden. Alternativ kann eine hörbar geprüfte REAPER-FX-Chain mit diesem Kit übernommen werden.
- Für Microtonic ein konkretes Preset mit deaktivierter interner Pattern-Wiedergabe wählen und die Pad-Rollen mit einem isolierten MIDI-Test bestätigen.
- Die Projektkopie und Renderdateien sind lokale Abnahmeunterlagen. Auf GitHub liegen Code, Profile und Prüfbericht.
