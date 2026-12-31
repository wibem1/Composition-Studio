# Composition Studio MCP – Phase 11: Universelle VST-Schnittstelle (`11.0.0-test.1`)

Branch: `feat/phase-11-universal-vst` (basierend auf `codex/phase-11`, Commit `ddec559`).  
Protokoll: `protocol = 1`, `phase = 11`, Serverversion `11.0.0-test.1`.  
Alle bisherigen Phase-1–11-Werkzeuge (18 Tools) bleiben vollständig erhalten; 10 neue Werkzeuge erweitern den Server auf **28 MCP-Tools**.

---

## 1. Neue MCP-Werkzeuge

### Lesen (`mode = "read"`)

| Tool | Zweck | Wichtige Felder |
|---|---|---|
| `cs_list_plugins` | Ermittelt alle geladenen Instrumente und Effekte auf **Spuren, Masterspur (`"MASTER"`), FX-Containern und verschachtelten Ketten** | Optional: `trackGuid`, `format` (`VST`/`VST3`/`AU`/`CLAP`/`JS`), `isInstrument`, `search`, `offset`, `limit` |
| `cs_list_parameters` | Liest von REAPER freigegebene Parameter inkl. `index`, `name`, `ident`, `normalized`, `value`, `formatted`, `min`, `max`, `mid`, `step`, `smallStep`, `largeStep`, `isToggle`, `automatable`, `snapshotHash` | Pflicht: `trackGuid`, `fxGuid`; optional: `search`, `offset`, `limit` |
| `cs_snapshot_plugin` | Speichert einen vollständigen Parameter-Snapshot persistent unter `CompositionStudioBridge/snapshots/<snapshotId>.json` | Pflicht: `trackGuid`, `fxGuid`; optional: `snapshotId`, `includeParams` |
| `cs_diff_snapshots` | Vergleicht zwei Snapshots (`snapshotA` vs. `snapshotB`) oder einen Snapshot gegen den Live-Zustand (`live: true`) | Pflicht: `snapshotA`; genau eines von `snapshotB` oder `live: true`; optional: `epsilon` |
| `cs_list_presets` | Liest aktives Preset, Index und Preset-Anzahl ohne Zustandsänderung | Pflicht: `trackGuid`, `fxGuid` |
| `cs_resolve_rvps_bindings` | Vergleicht gespeicherte RVPS-Track/FX-GUID-Bindings mit dem Live-RVPS-Inventar (read-only) | `projectId`, `session` (Inventar wird vom MCP-Server automatisch über `Codex Mix.py` gelesen) |

### Sicher schreiben (Freigabe in Composition Studio + Undo + Rollback)

| Tool | Zweck | Sicherheit |
|---|---|---|
| `cs_propose_param_changes` | Einzelne, mehrfache oder relative (`mode: "relative"`) Parameteränderungen (1–256 pro Auftrag) | Studio-Freigabe, `fxIdent`-Prüfung, Undo-Block, automatisches Pre-Change-Rollback-Snapshot & Rücknahme bei Fehler |
| `cs_propose_restore_snapshot` | Stellt einen gespeicherten Snapshot auf derselben Plugin-Instanz wieder her | `fxIdent`-Abgleich, Studio-Freigabe, Undo-Block, Rollback |
| `cs_propose_preset_change` | Wechselt Preset per `presetName` oder `presetIndex` | Studio-Freigabe, Undo-Block, Rollback auf vorheriges Preset |
| `cs_rebind_rvps` | Verbindet ein bestehendes `RVPS1:<trackGuid>`/`fxGuid`-Binding explizit mit einer verifizierten Live-RVPS-ID nach REAPER-Neustart | Verweigert mehrdeutige Namen und bereits vergebene Live-IDs; niemals stilles Auto-Binding |

---

## 2. Stabilisierung der RVPS-Bindings (Ursache & Lösung)

**Befund aus der Live-Untersuchung (2026-12-31):**
- In REAPER gespeicherte Bindings (`RVPS1:<trackGuid>`) enthielten `b90cbc19.2`, `b90cbc19.3`, `b90cbc19.4`.
- Die aktuell offenen RVPS-Instanzen trugen `e6e20d08.1`–`e6e20d08.6`.
- **Ursache:** Revolt Patchable Synth vergibt pro REAPER-Sitzung ein ephemeres ID-Präfix (`b90cbc19` → `e6e20d08`). Bei Neustart oder Projekt-Neuladen veraltet die gespeicherte `instanceId`. Zusätzlich entstehen bei gleichnamigen Instanzen (z. B. zweimal `"CS Bass"`) Mehrdeutigkeiten.

**Lösung:**
- Persistente Verankerung über `trackGuid` + `fxGuid` (unabhängig von Spurnummer und FX-Slot-Reihenfolge).
- `resolve_bindings` liefert explizite Zustände:
  - `bound_live` – gespeicherte `instanceId` und Name stimmen live überein
  - `rebind_candidate` – `instanceId` veraltet, aber **genau eine** freie Live-Instanz passt zum Namen
  - `ambiguous` – mehrere freie Live-Instanzen mit demselben Namen (**keine** automatische Bindung!)
  - `missing_live` – keine passende Live-Instanz vorhanden
  - `stale_fx_missing` – `fxGuid` fehlt auf der Spur (Plugin entfernt/ersetzt)
  - `awaiting_mcp` – neu angelegte Instanz wartet auf Erstzuordnung
- `rebind_rvps` speichert `previousInstanceId` und `previousSession` mit und aktualisiert das Binding erst nach eindeutiger Live-Prüfung.

---

## 3. Verifizierungsstatus & Plugin-Fähigkeitsübersicht

> **Strenge Trennung nach `DEVELOPMENT_STANDARDS.md`:**  
> Code-Tests auf macOS Ventura (Intel `x86_64`) wurden gegen Mock-REAPER-APIs und den echten Python-MCP-Stdio-Prozess durchgeführt. **Die installierte REAPER-Bridge im laufenden Projekt ist weiterhin `v10.0.0` (Phase 10)** und wurde für diese Entwicklung **nicht** überschrieben. Ein Live-Test von `11.0.0-test.1` in einer separaten REAPER-Testinstanz steht noch aus.

### Plugin-Bestandsaufnahme (macOS 13.7.8 Ventura Intel)

| Plugin | Lokal installiert? | Formate | Im laufenden Projekt? | Status Host-Schnittstelle |
|---|---|---|---|---|
| **Revolt Patchable Synth** | Ja | VST3, AU | Ja (6 Instanzen) | **Vollständig zugänglich** über `rvps_*` MCP (18 Tools, Sounddesign + interne Audiomessung) & zukünftig `cs_list_parameters`/`cs_propose_*` |
| **Battery 4** | Ja | VST3, VST | Ja (1 Instanz, `Soulesque`) | **Teilweise** – über `11.0.0-test.1` Host-Parameter erreichbar (im Mock getestet); Sample-Browser/Cell-UI/interne Kit-Auflösung über REAPER-Host nicht direkt zugänglich *(siehe `docs/PHASE-11-INSTRUMENTE.md`)* |
| **ValhallaRoom** | Ja | VST3, VST, AU | Ja (1 Instanz) | **Vollständig** über REAPER-Parameter/Presets nach Installation von `11.0.0-test.1` *(bisher noch nicht live abgefragt)* |
| **Arturia Pigments** | Ja | VST3, VST, AU | Nein | Installiert; Host-Parameter-Abfrage noch nicht live getestet |
| **HALion 7 / HALion Sonic** | Ja | AU | Nein | Installiert; Host-Parameter-Abfrage noch nicht live getestet |
| **u-he Bazille** | Ja | VST3, AU | Nein | Installiert; Host-Parameter-Abfrage noch nicht live getestet |
| **Spire** | Ja | VST3, VST | Nein | Installiert; Host-Parameter-Abfrage noch nicht live getestet |
| **Profit X Simulator** | Ja | VST3 | Nein | Installiert; Host-Parameter-Abfrage noch nicht live getestet |
| **EZdrummer 3** | Ja | VST3 (+ EZdrummer VST) | Nein | Installiert; Audio-Export in `docs/PHASE-11-INSTRUMENTE.md` bereits nativ belegt; Host-Parameter noch nicht mit `11.0.0-test.1` getestet |
| **OpenRB-338** | Ja | VST3 | Nein | Installiert (`OpenRB-338.vst3`); Host-Parameter-Abfrage noch nicht live getestet |

---

## 4. Automatisierter Testbericht (macOS 13.7.8 Ventura Intel `x86_64`)

- **Laufzeit:** Lua 5.4.9, Python 3.9.6
- **Syntaxprüfung:** `luac -p` auf `Codex VST.lua`, `Codex Revolt.lua`, `Codex Bridge.lua` – **PASS**
- **`lua tests/vst.lua`:** **PASS (12/12)** – Masterspur, reguläre Spuren, FX-Container & verschachteltes AU, Filterung/Pagination, Parameterabfrage & `snapshotHash`, veraltete/entfernte GUIDs, Snapshot speichern/vergleichen, Einzel-/Batch-/Relative-Änderung + Undo, ungültige Werte (`>1`, `NaN`, falscher Index), Rollback bei Fehler mitten im Batch, Snapshot-Restore, Preset-Abfrage & -Wechsel, RVPS-Stabilisierung (`ambiguous`, `rebind_candidate`, `missing_live`, `stale_fx_missing`, `bound_live`, explizites `rebind_rvps`).
- **`python3 -B tests/vst_mcp.py`:** **PASS** – JSON-RPC-2.0-Initialisierung, `-32002` vor `initialize`, `ping`, `tools/list` mit allen **28 Tools** (18 Bestand + 10 neu), Schema-Validierung gegen ungültige Argumente.

---

## 5. Installation / Aktualisierung (kontrolliert, ohne bestehende Konfiguration zu zerstören)

1. Dateien `Codex VST.lua`, `Codex Revolt.lua`, `Codex Bridge.lua` und `Composition Studio MCP.py` vom Branch `feat/phase-11-universal-vst` in das bestehende REAPER-Skriptverzeichnis `~/Library/Application Support/REAPER/Scripts/Composition Studio/` kopieren (vorheriges Backup der `v10.0.0`-Dateien anlegen!).
2. Bestehende MCP-Einträge in `~/.codex/config.toml` und `~/.gemini/config/plugins/migrated-settings/mcp_config.json` bleiben **unverändert** (selber Pfad und Aufruf).
3. Composition Studio in REAPER neu starten und `cs_get_project` prüfen: muss `serverVersion: "11.0.0-test.1"`, `phase: 11` und `vstCommands` melden.
4. Schreibende Live-Tests ausschließlich in einer **separaten Testprojekt-Kopie** durchführen.

---

## 6. Architekturplanung für spätere Phasen (noch nicht implementiert)

- **Universelles Audio-Rendering:** Asynchroner Bridge-Job auf Basis von REAPER Render-Aktionen (`RENDER_FILE`, `RENDER_BOUNDSFLAG`) in isolierte Temporärdateien ohne Veränderung der Projekt-Render-Einstellungen.
- **Instrumentenunabhängige Audioanalyse:** Wiederverwendung der bestehenden Python-Messroutinen (`Codex Mix.py` / `rvps_measure_clip`-Logik) für beliebige gerenderte Stems (Peak, RMS, LUFS, Centroid, Bandenergien, Korrelation).
- **Automationskurven:** Separate `TrackFX_GetEnvelope` / `InsertEnvelopePoint`-Befehle mit Snapshot-/Undo-Schutz und `mode = "proposal"`.
- **Mixer- & Routingsteuerung:** Read/Propose-API für Track-Volume, Pan, Mute/Solo, Sends und Bus-Routing mit strikter Schutzliste (`protected`).
- **Automatisierte Klangoptimierung:** Iterative Schleife (Render → Analyse → `propose_param_changes` → Studio-Freigabe → Re-Render) ohne blinde Auto-Applies.
- **Battery-4-Integration:** Fortführung der in `docs/PHASE-11-INSTRUMENTE.md` dokumentierten Soulesque-Kit-Prüfung (Ursache des stummen Offline-Renders klären, verifizierte FX-Chain als Vorlage).
- **KI-gestützte Arrangements:** Kombination aus `submit_composition`, `submit_arrangement`, `propose_instrument_setup` und `propose_param_changes` über nachvollziehbare Aktionspläne.
