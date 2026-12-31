# Architektur

Composition Studio läuft als Lua-ReaScript in REAPER. REAPER verwaltet Projekt, MIDI, Instrumente, Wiedergabe und Undo. Die modulare Architektur des Upstreams ist unter [docs/MODULARIZATION-DEVELOPMENT.md](docs/MODULARIZATION-DEVELOPMENT.md) beschrieben.

## Phase 11 · Instrumentenverwaltung

`Codex Instruments.lua` verbindet JSON-Instrumentenprofile mit Kit-Mappings und validiert semantische Schlagereignisse. Eine spurgebundene Projektbindung enthält die FX-GUID und die verwendeten Profilkopien. Die Übernahme nutzt denselben Vorschlagsworkflow wie MIDI-Bearbeitung. REAPER bleibt für Tempo-Map, FX-Zustand und Undo zuständig. [Schnittstelle und Prüfstand](docs/PHASE-11-INSTRUMENTE.md)

## Versionierter Entwicklungsstand bis Phase 10

| Teil | Aufgabe |
|---|---|
| Composition Studio | Dialoge, manuelle Freigabe, Projektänderungen und Undo |
| Composition Studio MCP | Python-Server über stdio für Zustandsabfragen und Vorschläge |
| Codex-Bridge | Lokale JSON-Aufträge und Ergebnisse mit Projekt- und Sitzungsbindung |
| MIDI und Arrangement | Revisionsprüfung, Noten und Controller, Items und Regionen |
| Revolt-Anbindung | Bindung von REAPER-Spuren an konkrete Synth-Instanzen |
| Mix Intelligence | Originalmessung, Vergleich, temporäre Filter und Rücknahme |
| Adaptive EQ-Suche | Einzeltests, Kombinationen und Bestätigung vor gemeinsamer Übernahme |

Konfiguration, Zugangsdaten, REAPER-Projekte und Bridge-Laufzeitdaten gehören außerhalb der versionierten Quellen.
