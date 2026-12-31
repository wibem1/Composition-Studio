# Live-Abnahmebericht – Composition Studio MCP `11.0.0-test.3`

- **Datum:** 2026-12-31
- **Plattform:** macOS 13.7.8 Ventura (Build `22H730`), Intel `x86_64`, REAPER 7.86, Lua 5.4.9, Python 3.9.6
- **Branch:** `feat/phase-11-universal-vst` (`wibem1/Composition-Studio`)
- **Backup der Vorversion `v10.0.0`:** `~/Library/Application Support/REAPER/Scripts/Composition Studio.backup-v10.0.0-20261231/`
- **Projektsicherheit:**
  - Das ursprüngliche musikalische Projekt (`{4CDC4214-EA50-0C48-A133-FA4C69A7FC45}`) blieb vollständig unverändert.
  - Die schreibende Vorschlagskette wurde im separaten ungespeicherten Testprojekt (`{5C096ADC-56DD-0249-800E-36B666D8E9A6}`) geprüft.

---

## 1. Behobene Fehler während der Live-Abnahme

| Version | Befund | Fix |
|---|---|---|
| `11.0.0-test.2` | Im installierten `v10.0.0`-Ordner fehlten `Codex Instruments.lua` und `InstrumentProfiles/`; außerdem fehlte in `Composition Studio.lua` der Dispatch-Hook für `r.stage == "vst_edit"`. | Dateien nachinstalliert und Dispatch-Hooks (`apply` / `verwerfen`) in `Composition Studio.lua` ergänzt. |
| `11.0.0-test.3` | **Live-Fund 1:** `JS: Master Limiter` lieferte ein Nicht-UTF-8-Byte (`0xe9`) in `Look Ahead (µs)`. | `sanitize_utf8` in `Codex VST.lua` + `errors="replace"`-Fallback in `Composition Studio MCP.py` (**live verifiziert: 10/10 Parameter lesbar**). |
| `11.0.0-test.3` | **Live-Fund 2:** `Battery 4 (Native Instruments) (64 out)` wurde als `vendor = "64 out"` geparst. | Kanal-Suffixe `(%d+ out)` / `(%d+ ch)` entfernt. *(Offener kosmetischer Hinweis: `HALion 7 ... (2->70ch)` parst noch `vendor = "2->70ch"`.)* |

---

## 2. Vollständige Live-Parameter- & Preset-Matrix (REAPER 7.86, Intel Mac)

### A) Hauptprojekt (`{4CDC4214-EA50-0C48-A133-FA4C69A7FC45}`) – 9/9 fehlerfrei

| Spur | Plugin | Format | Params | Presets | Einstufung |
|---|---|---|---:|---:|---|
| `Master` | `VST: ReaEQ (Cockos)` | VST | `16` | `24` | ✅ Vollständig |
| `Master` | `JS: Master Limiter` | JS | `10` | `0` | ✅ Vollständig (nach UTF-8-Fix) |
| `ValhallaRoom` | `AU: ValhallaRoom (Valhalla DSP, LLC)` | AU | `25` | `0` | ✅ Vollständig (`Snapshot`/`Diff` = `0`) |
| `Abendlicht Bass/E-Piano/Vibraphon` | `3× VST3i: Revolt Patchable Synth` | VST3 | `2.732` | `580` | ✅ Vollständig (`rvps_*` MCP + Host-Params) |
| `Abendlicht Bass/Vibraphon` | `2× JS: Mix Intelligence Cut (0.3.0-test2)` | JS | `7` | `0` | ✅ Vollständig inkl. `min`/`max`/`step` |
| `Abendlicht · Battery 4 (Soulesque)` | `VST3i: Battery 4 (Native Instruments)` | VST3 | `4.148` | `2.048` | ⚠️ Teilweise: unzugewiesene `#000..#4147` (`fmt='n/a'`) bis zur Zuweisung in Battery 4 |

### B) Separates Testprojekt (`{5C096ADC-56DD-0249-800E-36B666D8E9A6}`) – 10/10 fehlerfrei

| Plugin | Format | Params | Presets (Index / Anzahl) | Klanggestalterische Treffer (Keyword-Suche) | Einstufung |
|---|---|---:|---|---|---|
| **Arturia Pigments** | VST3i | **`4.449`** | `'ProgramList: ProgramChan'` (`-1 / 2048`) | `cutoff: 11` (`F1 Cutoff` #165, `F2 Cutoff` #183, `FX A1..A3` #1702+), `filter: 110`, `res: 302`, `attack: 29`, `decay: 26`, `release: 39`, `macro: 4`, `lfo: 84`, `reverb: 67`, `drive: 73` | ✅ Vollständig & exzellent steuerbar |
| **HALion 7** | VST3i | **`9.796`** | `'MIDI Channel 1: MIDI Channel 1'` (`-1 / 64`) | Slot-Mixer (`S1 Mute/Solo/Volume/Pan/PC`), Quick Controls (`S1 QC1 Filter.Cutoff`, `QC2 Filter.Resonance`, `QC3 Filter.Distortion`), `res: 130` | ✅ Stark über Slot-Mixer & Quick Controls |
| **u-he Bazille** | VST3i | **`2.394`** | `'Program 0'` (`0 / 128`) | `Output`, `Voices`, `Voice Stack`, `Mode`, `Glide`, `cutoff: 4` (#189/#201/#213/#223), `filter: 2`, `res: 20`, `attack: 6`, `decay: 5`, `release: 6`, `drive: 1` | ✅ Vollständig & exzellent steuerbar |
| **Spire** | VST3i | **`738`** | `'<empty>'` (`0 / 128`) | `mode`, `poly`, `glide`, `drift`, `x-comp`, `macro: 4` (`macro1..4` #714–#717), `lfo: 64`, `res: 4`, `decay: 1`, `drive: 1` | ✅ Kompakt & exzellent steuerbar |
| **OpenRB-338** | VST3i | **`2.202`** | `''` (`-1 / 0`) | `Shuffle`, `Master Level`, `Compressor/PCF Insert`, `Channel 1 On/Level/Pan/Delay Send`, `cutoff: 2`, `res: 23`, `attack: 1`, `decay: 12` | ✅ Vollständig & sehr gut steuerbar |
| **EZdrummer 3** | VST3i | **`2.184`** | `'Basic'` (`-1 / 0`) | `Reverb - Time`, `Dynamics - Compression`, `Pitch - Heads/Cymbals`, `Mic Bleed OH/Amb` | ⚠️ Gut für Mixer/Makros (keine Einzel-Artikulationen über Host-Params) |
| **Profit X Simulator V1** | VST3i | **`2.084`** | `''` (`-1 / 0`) | `Bypass` + rohe `MIDI CC 0\|0..`-Slots (keine semantischen Parameternamen) | ⚠️ Eingeschränkt (Steuerung primär über MIDI CC) |
| **ValhallaRoom** | AU | **`25`** | `''` (`-1 / 0`) | `mix`, `predelay`, `decay`, `HiCut`, `earlyLateMix`, `lateSize`, `lateCross`, `lateModRate` | ✅ Vollständig |
| **Master ReaEQ** | VST | **`16`** | `''` (`-1 / 24`) | Freq/Gain/BW je Band | ✅ Vollständig |
| **Master Limiter** | JS | **`10`** | `''` (`-1 / 0`) | Threshold, Look Ahead, Attack, Hold, Release, Limit, Reduction, Bypass, Wet, Delta | ✅ Vollständig |

---

## 3. Live-Verifizierung: Vorschlagskette, Snapshots & RVPS-Stabilisierung

* **Schreibender Live-Vorschlag (`ValhallaRoom` im Testprojekt):**
  * `cs_snapshot_plugin` (`valhalla_pre_prop`, Hash `e66528bf`) → **`status: "read"`** ✅
  * `cs_propose_param_changes` (`index: 0, relative -0.15`, `index: 2, absolute 0.35`) → **`status: "ready"`, `proposalId: "1798718113-3"`** (wartet korrekt auf manuelle Freigabe in Composition Studio – kein ungefragtes Überschreiben!) ✅
* **RVPS-Stabilisierung (`cs_resolve_rvps_bindings` im Hauptprojekt):**
  * Alle 3 gespeicherten Bindings (`b90cbc19.*`) wurden korrekt als **`ambiguous`** mit Duplikat-Kandidaten (`e6e20d08.1/.4`, `.2/.5`, `.3/.6`) erkannt – **kein stilles Auto-Binding!** ✅
* **Regression `cs_list_instruments`:** `status: "read"`, 3 Instrument- & 3 Mapping-Profile ✅

---

## 4. Noch offen

1. In Composition Studio die offene Probe-Vorschau **`1798718113-3`** (`ValhallaRoom`) manuell anwenden → Snapshot-Vergleich / Restore / Undo-Test im Testprojekt bestätigen (oder verwerfen).
2. Kleiner Parser-Feinschliff für `HALion 7`-Kanal-Suffix `(2->70ch)` → `vendor = "Steinberg Media Technologies"`.
3. `cs_rebind_rvps` nach REAPER-Neustart an einer eindeutig benannten RVPS-Instanz live durchführen.
4. Antigravity neu laden/neu starten, damit die eingebaute MCP-Toolliste automatisch die 10 neuen `11.0.0-test.3`-Tools anzeigt.
