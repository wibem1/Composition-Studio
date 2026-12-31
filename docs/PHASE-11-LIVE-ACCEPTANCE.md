# Live-Abnahmebericht – Composition Studio MCP `11.0.0-test.3`

- **Datum:** 2026-12-31
- **Plattform:** macOS 13.7.8 Ventura (Build `22H730`), Intel `x86_64`, REAPER 7.86, Lua 5.4.9, Python 3.9.6
- **Branch:** `feat/phase-11-universal-vst` (`wibem1/Composition-Studio`)
- **Backup der Vorversion `v10.0.0`:** `~/Library/Application Support/REAPER/Scripts/Composition Studio.backup-v10.0.0-20261231/`
- **Musikalische Projektsicherheit:** Das geöffnete Projekt (`{4CDC4214-EA50-0C48-A133-FA4C69A7FC45}`, 5 Spuren, 120 BPM) blieb vollständig unverändert (ausschließlich lesende Live-Tests).

---

## 1. Gefundene und behobene Fehler während der Live-Abnahme

| Version | Befund | Fix |
|---|---|---|
| `11.0.0-test.2` | Im installierten `v10.0.0`-Ordner fehlten `Codex Instruments.lua` und `InstrumentProfiles/`; außerdem fehlte in `Composition Studio.lua` der Dispatch-Hook für `r.stage == "vst_edit"` (`apply` / `verwerfen`). | Beide Dateien installiert und Dispatch-Hooks in `Composition Studio.lua` ergänzt. |
| `11.0.0-test.3` | **Live-Fund 1:** `JS: Master Limiter` lieferte ein Nicht-UTF-8-Byte (`0xe9`) im Parameterlabel (`Look Ahead (µs)`), wodurch `json.loads` abbrach. | UTF-8-Sanitizer in `Codex VST.lua` (`sanitize_utf8`) und `errors="replace"`-Fallback in `Composition Studio MCP.py`. **Live verifiziert:** alle 10 Parameter lesbar! |
| `11.0.0-test.3` | **Live-Fund 2:** `Battery 4 (Native Instruments) (64 out)` wurde als `vendor = "64 out"` geparst. | Kanal-Suffix `(%d+ out)` / `(%d+ ch)` wird vor der Vendor-Extraktion entfernt. |

---

## 2. Live-Ergebnisse im geöffneten REAPER-Projekt (`9/9 Plugins`)

Alle 9 geladenen Plugins wurden über `cs_list_plugins`, `cs_list_parameters` und `cs_list_presets` **fehlerfrei** ausgelesen:

| Spur | Plugin | Format | Hersteller | Inst. | Parameter | Preset (Index / Anzahl) | Hash | Live-Status |
|---|---|---|---|---|---:|---|---|---|
| `Master` | `VST: ReaEQ (Cockos)` | VST | Cockos | Nein | `16` | `(leer)` (`-1 / 24`) | `ee85ef49` | ✅ Vollständig lesbar |
| `Master` | `JS: Master Limiter` | JS | — | Nein | `10` | `(leer)` (`-1 / 0`) | — | ✅ Lesbar nach `11.0.0-test.3`-UTF-8-Fix |
| `ValhallaRoom` | `AU: ValhallaRoom (Valhalla DSP, LLC)` | AU | Valhalla DSP, LLC | Nein | `25` | `(leer)` (`-1 / 0`) | `e66528bf` | ✅ Vollständig lesbar (`Snapshot` + `Diff` = **0 Änderungen**) |
| `Abendlicht Bass` | `VST3i: Revolt Patchable Synth` | VST3 | Warsaw Wave | Ja | `2732` | `Abendlicht - Samtbass` (`249 / 580`) | `928d924b` | ✅ Vollständig lesbar + `rvps_*` MCP |
| `Abendlicht Bass` | `JS: Mix Intelligence Cut (0.3.0-test2)` | JS | 0.3.0-test2 | Nein | `7` | `(leer)` (`-1 / 0`) | `6e50529f` | ✅ Vollständig lesbar inkl. `min`/`max`/`step` |
| `Abendlicht E-Piano` | `VST3i: Revolt Patchable Synth` | VST3 | Warsaw Wave | Ja | `2732` | `Abendlicht - Filz und Kupfer` (`7 / 580`) | `7ba01705` | ✅ Vollständig lesbar + `rvps_*` MCP |
| `Abendlicht Vibraphon` | `VST3i: Revolt Patchable Synth` | VST3 | Warsaw Wave | Ja | `2732` | `Abendlicht - Silberstab` (`10 / 580`) | `50ec7ce0` | ✅ Vollständig lesbar + `rvps_*` MCP |
| `Abendlicht Vibraphon` | `JS: Mix Intelligence Cut (0.3.0-test2)` | JS | 0.3.0-test2 | Nein | `7` | `(leer)` (`-1 / 0`) | `23d23f0a` | ✅ Vollständig lesbar inkl. `min`/`max`/`step` |
| `Abendlicht · Battery 4 (Soulesque)` | `VST3i: Battery 4 (Native Instruments) (64 out)` | VST3 | Native Instruments* | Ja | `4148` | `(leer)` (`-1 / 2048`) | `e6e9011b` | ⚠️ Nur unzugewiesene Slots (`#000..#4147`, `fmt='n/a'`). **Wichtige Grenze:** Host-Automationsnamen erscheinen erst, nachdem Zellen in Battery 4 explizit einer Host-Automations-ID zugewiesen wurden! |

*(\*Vendor-Parser ab `11.0.0-test.3` korrigiert; wird ab nächstem Studio-Neustart als `Native Instruments` gemeldet.)*

---

## 3. Live-Verifizierung: Snapshot, Diff & RVPS-Wiederzuordnung

* **`cs_snapshot_plugin` + `cs_diff_snapshots` (`ValhallaRoom`):**
  * Snapshot `live_valhalla_01` gespeichert (`25` Parameter, Hash `e66528bf`).
  * Live-Diff gegen den laufenden Zustand: `changedCount = 0` (**PASS**).
* **`cs_resolve_rvps_bindings` (echte 6 offene RVPS-Instanzen vs. gespeicherte Bindings):**
  * `Abendlicht Bass` (`b90cbc19.2`) → **`ambiguous`** (`e6e20d08.1`, `e6e20d08.4` beide `"CS Bass"`)
  * `Abendlicht E-Piano` (`b90cbc19.4`) → **`ambiguous`** (`e6e20d08.2`, `e6e20d08.5` beide `"CS E-Piano"`)
  * `Abendlicht Vibraphon` (`b90cbc19.3`) → **`ambiguous`** (`e6e20d08.3`, `e6e20d08.6` beide `"CS Vibraphon"`)
  * **Kein falsches Auto-Binding ausgelöst!** (**PASS**)
* **Regression `cs_list_instruments`:** `status: "read"`, 3 Instrument-Profile, 3 Mapping-Profile (**PASS**).

---

## 4. Noch offen (erfordert separates ungespeichertes REAPER-Testprojekt)

Um das musikalische Ausgangsprojekt nicht zu verändern, stehen folgende **schreibende und plugin-spezifische** Live-Tests noch aus:
1. Schreibende Tests in einem **separaten Testprojekt**: `cs_propose_param_changes` (einzeln, Batch, relativ), `cs_propose_restore_snapshot`, `cs_propose_preset_change`, REAPER Undo & Rollback.
2. Live-Parameterzählung für noch nicht im aktuellen Projekt geladene, aber installierte Plugins: **Arturia Pigments**, **HALion 7**, **u-he Bazille**, **Spire**, **Profit X Simulator**, **EZdrummer 3**, **OpenRB-338**.
3. `cs_rebind_rvps` nach REAPER-Neustart an einer eindeutig benannten Instanz (ohne Namensduplikat).
4. Antigravity-MCP-Prozess neu laden (oder Antigravity neu starten), damit das interne Lazy-Tool-Schema die 10 neuen `11.0.0-test.3`-Tools automatisch anzeigt.
