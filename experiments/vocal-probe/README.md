# Vocal Composition – Probe 0.1.0 (UNGETESTET)
Ziel: Liedtext → gemeinsam komponierte Gesangsmelodie und Begleitung → Synthesizer V / REAPER. Eigener Arbeitsbereich ausschließlich in der hellen Studioansicht, gemeinsamer Chat, Modellwahl und Projektgedächtnis. Kompaktansicht unverändert.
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
Festes Testmaterial, keine KI-Komposition, keine automatische Bridge, keine Plugin-Autoinstallation. Keine native oder automatisierte Ausführung bisher. Main und Updatekanal unverändert.