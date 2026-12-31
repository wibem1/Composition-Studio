# Architektur

Composition Studio läuft als Lua-ReaScript in REAPER. REAPER verwaltet Projekt, MIDI, Instrumente, Wiedergabe und Undo. Die modulare Architektur des Upstreams ist unter [docs/MODULARIZATION-DEVELOPMENT.md](docs/MODULARIZATION-DEVELOPMENT.md) beschrieben.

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
