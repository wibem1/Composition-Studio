## 11.0.0-test.5 (Phase 11 · Schreibende Live-Abnahme bestanden)

- **Fix:** `Codex VST.lua` übergibt jetzt `stage = "vst_edit"` an `workflow_adapter.offer(...)`; `Composition Studio.lua` akzeptiert zusätzlich `vst_params` / `vst_restore` / `vst_preset` für bereits gespeicherte Vorschläge.
- **Live-Abnahme bestanden (REAPER 7.86, Intel macOS 13.7.8):** Vorschlag `1798718113-3` (`ValhallaRoom` AU) über Composition Studio manuell freigegeben und angewandt (`status: "applied"`, `changedCount: 2`, automatischer Rollback-Snapshot `rollback_1798718695_7af20cab`).

## 11.0.0-test.4 (Phase 11 · VST-Identity-Guard)

- `Composition Studio.lua`: `vst_edit`-Vorschläge werden vom MIDI-Item-Source-Guard entkoppelt und durch den eigenen `VST_IDENTITY_GUARD` (`trackGuid`, `fxGuid`, `fxIdent`, Undo & Rollback) abgesichert.

## 11.0.0-test.3 (Phase 11 · Live-Abnahme & Korrekturen)

- UTF-8-Sanitizer (`sanitize_utf8` in `Codex VST.lua` + `errors="replace"` in `Composition Studio MCP.py`): behebt Lesefehler bei `JS: Master Limiter` (`0xe9` in Parameterlabel).
- Vendor-Parser in `Codex VST.lua`: entfernt Kanal-Suffixe wie `(64 out)` vor der Hersteller-Extraktion (`Battery 4`).
- Live-Abnahmebericht unter [docs/PHASE-11-LIVE-ACCEPTANCE.md](docs/PHASE-11-LIVE-ACCEPTANCE.md).

## 11.0.0-test.2 (Phase 11 · Studio-Dispatch & Installer)

- `Composition Studio.lua`: Dispatch-Hooks für `r.stage == "vst_edit"` (`apply` / `verwerfen`) ergänzt.
- Kontrollierte Installer-/Rollback-Skripte (`tools/install-phase11-vst.sh`, `tools/restore-v10.sh`).

## 11.0.0-test.1 (Phase 11 · Universelle VST-Schnittstelle)

- Neues Modul `Codex VST.lua`: universelle Erkennung von VST/VST3/AU/CLAP/JS-Plugins über Spuren, Masterspur (`"MASTER"`), FX-Container und verschachtelte Ketten; Parameterabfrage mit Suche/Pagination/`snapshotHash`; Snapshots & Diff; Preset-Abfrage; freigabepflichtige Änderungen (einzeln, Batch, relativ), Snapshot-Restore und Preset-Wechsel mit Undo und automatischem Rollback.
- `Codex Revolt.lua`: Live-Binding-Auflösung (`resolve_bindings`) gegen ephemere RVPS-Sitzungspräfixe (`bound_live`, `rebind_candidate`, `ambiguous`, `missing_live`, `stale_fx_missing`, `awaiting_mcp`) und explizites `rebind_rvps` ohne stilles Auto-Binding bei Mehrdeutigkeit.
- `Composition Studio MCP.py` (`11.0.0-test.1`): 10 neue MCP-Tools (`28` gesamt) unter Erhalt aller 18 bestehenden Phase-1–11-Tools.
- Automatisierte Tests unter macOS 13.7.8 Ventura Intel (`x86_64`): `luac -p`, `lua tests/vst.lua` (12/12 PASS), `python3 -B tests/vst_mcp.py` (PASS). Live-Installation in REAPER steht aus (aktuell laufende Bridge: `10.0.0`).
- Dokumentation: [PHASE-11-UNIVERSAL-VST.md](docs/PHASE-11-UNIVERSAL-VST.md).

## Phase 11 · Entwicklungsstand

Versionierte Drum-Profile, Live-FX-Inventar, klare FX-GUID-Zuordnung sowie freigabepflichtige Instrumenteneinrichtung mit MIDI und Undo. [Prüfstand](docs/PHASE-11-INSTRUMENTE.md)

# Änderungsverlauf

## Unveröffentlicht

- Messtechnischen Stand vorläufig abgeschlossen und den Vorschlag für den musikalischen Workflow in REAPER dokumentiert.

- KI-gestützte EQ- und Mix-Intelligence-Entwicklung mit Phase 10 abgeschlossen und Teststand konsolidiert.

- Versionsstand, Architektur und Arbeitsablauf für die Projektentwicklung dokumentiert.
- Lokale Laufzeitdateien und typische Konfigurationsartefakte vom versehentlichen Staging ausgenommen.

## Importierter Entwicklungsstand 1.9-test7 / Bridge 10.0.0

- Phase 10 ergänzt Einzeltests im Gesamtmix und Kombinationen qualifizierter Filter mit separater Bestätigung.
- Phase 9 ergänzt adaptive EQ-Varianten und eine wiederholte Messung des besten Kandidaten.
- Phase 8 ergänzt gemeinsame EQ-Freigabe, Kontrollmessung und Rücknahme.
- Phase 7 ergänzt revisionsgebundene MIDI-Controlleränderungen.
- Phase 6 ergänzt MIDI-Lesezugriff und Vorschläge für einzelne Noten.
- Phase 1–5 führen die Codex-Bridge, Revolt-Zuordnungen, Arrangement, Mixanalyse und den MCP-Server ein.

## 0.3-test8

- Der Updater prüft auf Downgrades.
