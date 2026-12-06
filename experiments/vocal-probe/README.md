# Vocal Composition – Probe 0.1.1 (MOCK-GEPRÜFT, HOSTTEST OFFEN)
Ziel: Liedtext → gemeinsam komponierte Gesangsmelodie und Begleitung → Synthesizer V / REAPER. Eigener Arbeitsbereich ausschließlich in der hellen Studioansicht, gemeinsamer Chat, Modellwahl und Projektgedächtnis. Kompaktansicht unverändert.
Verbindliches Gesamtkonzept: [Vocal Studio](../../docs/VOCAL-STUDIO.md).
## Erster Hosttest
1. Neues leeres REAPER-Projekt öffnen. REAPER-Vocal-Probe.lua über Aktionen laden und ausführen. Erzeugt acht Takte Klavier-MIDI, C-Dur, 100 BPM, 4/4. Pianoteq manuell zuweisen.
2. Zweite Spur mit normalem Synthesizer V Studio Pro Instrument-Plugin anlegen. Leeres internes Projekt mit genau einer Gesangsspur, englische Stimme manuell auswählen. SynthV-Vocal-Probe.lua über den SynthV-Scripts-Ordner installieren und innerhalb der Plugininstanz ausführen (nicht Standalone).
3. PASS-Dialog bestätigt 24 Noten samt Text, Position und Dauer durch Rücklesen. Tempo im Plugin auf 100 BPM setzen, falls nicht synchronisiert. Wiedergabe in REAPER starten; Stopp, Start bei Takt 5 und Speichern/erneutes Öffnen prüfen. Bei Bedarf dokumentierten ARA Bridge Mode separat testen.
4. Ergebnis mit Versionen und etwaiger Fehlermeldung dokumentieren. Keine bestehende Komposition verwenden. Keine KI-Aufrufe.
## Folgeschritt
Erst nach erfolgreichem Hosttest die externe Datenübergabe erproben: vorhandene SynthV Agent Bridge (https://github.com/SynthVCopilot/synthv-agent-bridge) auf Lizenz, konkrete API, Instanzbindung und Fehlerfälle prüfen; keine ungeprüfte Übernahme. Gemeinsames versioniertes Noten-/Textformat mit Timing, validierter Übernahme und Rücklesen; keine beliebige Ausführung von Modellcode. Danach Maestro Composition Lab Textanalyse und Composition Studio MIDI-Engine wiederverwenden. Vor Integration bestehende src/manifest.json und Buildregeln beachten. Deutsche Aussprache separat prüfen.
## Quellen
https://resource.dreamtonics.com/scripting/ und https://dreamtonics.zendesk.com/hc/en-us/articles/48891150933145-Synchronizing-Playback-Position-and-Tempo-with-Your-DAW-Using-the-Plugin
## Grenzen
Festes Testmaterial, keine KI-Komposition, keine automatische Bridge, keine Plugin-Autoinstallation. Keine native Ausführung bisher. Main und Updatekanal unverändert.

## Prüfung 0.1.1 – 06.12.2026
Die REAPER-Variante kontrolliert jetzt Tempo-/Schreiboperationen und 64 MIDI-Noten, bei Fehlern gezielte Rücknahme des eigenen Undo-Blocks. Sieben lokale Lua-Mockfälle mit texlua bestanden: SynthV Erfolg, belegtes Ziel, Schreibfehler mit Rücknahme; REAPER Erfolg, belegtes Projekt, Schreibfehler mit Rücknahme, Abbruch. Reproduzierbar mit `texlua experiments/vocal-probe/test_mock.lua` im Repo-Root. Keine echte Plugin-Instanz oder Audio geprüft.

## Bridge-Befund
Upstream README (https://github.com/SynthVCopilot/synthv-agent-bridge) nennt 0.3.2, Pro >=2.1.2, Node >=20.10, Apache-2.0; stdio MCP und lokale JSON-Dateien, kein Netzwerkport. Reale Hosttests laut Autor mit 2.2.1/2.3.0, nicht ausdrücklich REAPER-Plugininstanz. Diese Instanzbindung zuerst prüfen. `sv_status` (connected/fresh) und lesende Zielprüfung vor Schreiboperationen; Schema der Schreibaktion über sv_describe abrufen. Keine automatische Sängerwahl über Skript-API. Keine Bridge-Dateien übernommen oder installiert. Kein Grund für eine zweite allgemeine Bridge, sofern Plugin-Test gelingt; ggf. schmaler MCP-Client als Adapter. Native Synchronisation ohne ARA erfordert gleiche Tempo-/Taktkarte, siehe https://sv2.docs.dreamtonics.com/en/inst-plugin.
