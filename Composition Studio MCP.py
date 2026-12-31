"""Composition Studio MCP over local stdio. The Lua bridge owns all REAPER writes."""
import fcntl
import json
import math
import os
from pathlib import Path
import re
import runpy
import sys
import tempfile
import time
import uuid

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1] / "CompositionStudioBridge"
VERSION = "11.0.0-test.5"
VERSIONS = ("2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05")
LIMIT = 1024 * 1024
TOOLS = {}
VST_READ_COMMANDS = (
    "list_plugins",
    "list_parameters",
    "snapshot_plugin",
    "diff_snapshots",
    "list_presets",
    "resolve_rvps_bindings",
)
VST_WRITE_COMMANDS = (
    "propose_param_changes",
    "propose_restore_snapshot",
    "propose_preset_change",
)


def require(ok, message):
    if not ok:
        raise ValueError(message)


def obj(fields, optional=()):
    return dict(type="object", properties=fields, additionalProperties=False,
                required=[k for k in fields if k not in optional])


def array(items, minimum, maximum):
    return dict(type="array", items=items, minItems=minimum, maxItems=maximum)


def number(lo, hi, kind="number"):
    return dict(type=kind, minimum=lo, maximum=hi)


def tool(name, description, fields, optional=(), write=False):
    if write:
        fields = dict(projectId=TEXT, session=TEXT, requestId=RID, **fields)
        optional = (*optional, "requestId")
        description += (" Use projectId and session from cs_get_project. Optional requestId: "
                        "unique 32 lowercase hex digits. Poll cs_get_result with the returned ID.")
    key = "cs_" + name
    TOOLS[key] = dict(name=key, description=description, inputSchema=obj(fields, optional),
                      annotations=dict(readOnlyHint=not write, destructiveHint=False,
                                       idempotentHint=not write, openWorldHint=False))


TEXT = {"type": "string", "minLength": 1, "maxLength": 256}
SNAP_ID = dict(TEXT, maxLength=64, pattern="^[a-zA-Z0-9_-]{8,64}$")
RID = dict(TEXT, pattern="^[a-f0-9]{32}$", maxLength=32)
QN = number(0, 1000000)
BYTE = number(0, 127, "integer")
TEMPO = number(20, 400)
NOTE = dict(array(number(0, 1000000), 4, 4),
            description="[startQN, durationQN, pitch 0..127, velocity 1..127]. QN means quarter notes.")
TRACK = obj(dict(name=TEXT, program=BYTE, channel=number(0, 15, "integer"),
                 notes=array(NOTE, 1, 20000),
                 ccEvents=array(obj(dict(at=QN, controller=BYTE, value=BYTE)), 0, 20000)),
            ("program", "channel", "ccEvents"))
SCORE = obj(dict(title=TEXT, bpm=TEMPO, timeSignature=array(number(1, 64, "integer"), 2, 2),
                 tracks=array(TRACK, 1, 128),
                 tempoEvents=array(obj(dict(at=QN, bpm=TEMPO)), 0, 10000),
                 pedalEvents=array(obj(dict(at=QN, value=BYTE)), 0, 10000)),
            ("title", "timeSignature", "tempoEvents", "pedalEvents"))
ITEM = dict(trackGuid=TEXT, itemGuid=TEXT)
MIX = dict(startQN=QN, endQN=QN, targets=array(obj(
    dict(trackGuid=TEXT, fxGuid=TEXT, instance=TEXT, instanceId=TEXT, protected={"type": "boolean"}),
    ("protected",)), 2, 16))

INDEX = number(0, 10000000, "integer")
CHANGE = obj(dict(op=dict(TEXT, enum=["update", "insert", "delete"]), index=INDEX, pitch=BYTE,
                  velocity=number(1, 127, "integer"), channel=number(0, 15, "integer"),
                  startQN=QN, durationQN=number(1e-10, 1000000), muted={"type": "boolean"}),
             ("index", "pitch", "velocity", "channel", "startQN", "durationQN", "muted"))
tool("read_midi", "Read active source notes and controller events by GUID from cs_list_tracks. Absolute project QN, zero-based indices and channels. For paging pass detail.nextOffset as offset and repeat detail.revision.",
     dict(**ITEM, offset=INDEX, limit=number(1, 512, "integer"), revision=TEXT), ("offset", "limit", "revision"), write=True)
TOOLS["cs_read_midi"]["annotations"].update(readOnlyHint=True, idempotentHint=True)
tool("edit_midi", "Propose in-place note edits only. Requires manual Studio approval. Use detail.revision from cs_read_midi per item. Update by original index and changed fields, delete by index only, insert with pitch, velocity, absolute startQN and durationQN. Channels 0-15. Max 1024 operations total.",
     dict(targets=array(obj(dict(**ITEM, revision=TEXT, changes=array(CHANGE, 1, 1024))), 1, 32)), write=True)

CC_CHANGE = obj(dict(op=dict(TEXT, enum=["update", "insert", "delete"]), index=INDEX,
                     controller=number(0, 119, "integer"), value=BYTE, atQN=QN,
                     channel=number(0, 15, "integer"), muted={"type": "boolean"}),
                ("index", "controller", "value", "atQN", "channel", "muted"))
tool("edit_cc", "Propose Control Change edits only. Manual Studio approval required. Use detail.revision and original controllers[].index from cs_read_midi (status 176, data1=controller 0-119, data2=value). Update by index and changed fields, delete by index only, insert with absolute atQN, channel 0-15, controller and value 0-127. Max 1024 operations total.",
     dict(targets=array(obj(dict(**ITEM, revision=TEXT, changes=array(CC_CHANGE, 1, 1024))), 1, 32)), write=True)

PROFILE_REF = obj(dict(id=TEXT, version=number(1, 9999, "integer")))
INSTRUMENT_TARGET = obj(dict(name=TEXT, instrument=PROFILE_REF, mapping=PROFILE_REF,
                             source=obj(dict(trackGuid=TEXT, fxGuid=TEXT)), muted={"type": "boolean"}),
                        ("source", "muted"))
DRUM_HIT = obj(dict(role=TEXT, articulation=TEXT, atQN=QN,
                    durationQN=number(.000001, 1000000), velocity=number(1, 127, "integer")))
tool("list_instruments", "Read Phase 11 profiles, project bindings, loaded FX and the paged REAPER FX catalog. Filter matches FX display names.",
     dict(filter=dict(TEXT, maxLength=120), offset=number(0, 20000, "integer"), limit=number(1, 250, "integer")),
     ("filter", "offset", "limit"), write=True)
TOOLS["cs_list_instruments"]["annotations"].update(readOnlyHint=True, idempotentHint=True)
tool("propose_instrument_setup", "Propose one or two new instrument tracks with the same semantic drum performance. Use absolute project QN. The optional source copies a configured FX by track and FX GUID. Set muted on one target for A/B. Manual Studio approval required.",
     dict(startQN=QN, endQN=QN, hits=array(DRUM_HIT, 1, 4000), targets=array(INSTRUMENT_TARGET, 1, 2)), write=True)

# ===== Phase 11: Universal VST / VST3 / AU / CLAP / JS Interface =====
FX_TARGET = dict(trackGuid=TEXT, fxGuid=TEXT)
PARAM_CHANGE = obj(dict(
    index=number(0, 100000, "integer"),
    value=number(-1.0, 1.0),
    mode=dict(TEXT, enum=["absolute", "relative"]),
), ("mode",))

tool("list_plugins", "List loaded instruments and effects across all tracks, Master track ('MASTER'), FX containers and nested chains. Supports filtering by trackGuid, format (VST/VST3/AU/CLAP/JS), isInstrument, search and pagination.",
     dict(trackGuid=TEXT, format=TEXT, isInstrument={"type": "boolean"},
          search=dict(TEXT, maxLength=120),
          offset=number(0, 20000, "integer"), limit=number(1, 250, "integer")),
     ("trackGuid", "format", "isInstrument", "search", "offset", "limit"), write=True)
TOOLS["cs_list_plugins"]["annotations"].update(readOnlyHint=True, idempotentHint=True)

tool("list_parameters", "Read REAPER-exposed parameters for a plugin identified by trackGuid and fxGuid. Returns normalized/formatted values, min/max/mid, step sizes, toggle flag, parameter ident and snapshotHash. Supports search and pagination.",
     dict(**FX_TARGET, search=dict(TEXT, maxLength=120),
          offset=number(0, 100000, "integer"), limit=number(1, 250, "integer")),
     ("search", "offset", "limit"), write=True)
TOOLS["cs_list_parameters"]["annotations"].update(readOnlyHint=True, idempotentHint=True)

tool("snapshot_plugin", "Capture a full parameter snapshot of a plugin identified by trackGuid and fxGuid. Stored persistently in CompositionStudioBridge/snapshots/.",
     dict(**FX_TARGET, snapshotId=SNAP_ID, includeParams={"type": "boolean"}),
     ("snapshotId", "includeParams"), write=True)
TOOLS["cs_snapshot_plugin"]["annotations"].update(readOnlyHint=True, idempotentHint=True)

tool("diff_snapshots", "Compare two saved plugin parameter snapshots (snapshotA vs snapshotB), or compare snapshotA against the live plugin state when live=true.",
     dict(snapshotA=SNAP_ID, snapshotB=SNAP_ID, live={"type": "boolean"}, epsilon=number(0, 1)),
     ("snapshotB", "live", "epsilon"), write=True)
TOOLS["cs_diff_snapshots"]["annotations"].update(readOnlyHint=True, idempotentHint=True)

tool("list_presets", "Read active preset name, index and count for a plugin without modifying plugin state.",
     dict(**FX_TARGET), write=True)
TOOLS["cs_list_presets"]["annotations"].update(readOnlyHint=True, idempotentHint=True)

tool("propose_param_changes", "Propose single, batch or relative parameter changes for a plugin identified by trackGuid and fxGuid. Requires manual Studio approval; wraps execution in an Undo block with automatic rollback on failure.",
     dict(**FX_TARGET, changes=array(PARAM_CHANGE, 1, 256)), write=True)

tool("propose_restore_snapshot", "Propose restoring a previously saved parameter snapshot to its matching plugin (verified by fxIdent). Manual Studio approval required; supports Undo and rollback.",
     dict(snapshotId=SNAP_ID, trackGuid=TEXT, fxGuid=TEXT), ("trackGuid", "fxGuid"), write=True)

tool("propose_preset_change", "Propose switching a plugin preset by presetName or presetIndex. Manual Studio approval required; captures rollback snapshot and wraps in Undo block.",
     dict(**FX_TARGET, presetName=TEXT, presetIndex=number(0, 100000, "integer")),
     ("presetName", "presetIndex"), write=True)

tool("resolve_rvps_bindings", "Check stored RVPS track bindings against the live RVPS MCP inventory. Reports bound_live, rebind_candidate, ambiguous, missing_live, stale_fx_missing or awaiting_mcp without changing anything.",
     {}, write=True)
TOOLS["cs_resolve_rvps_bindings"]["annotations"].update(readOnlyHint=True, idempotentHint=True)

tool("rebind_rvps", "Explicitly rebind a stored RVPS track/FX-GUID to a verified live RVPS instance ID and name after a REAPER restart or session change. Refuses ambiguous or duplicate targets.",
     dict(**ITEM, proposalId=TEXT, fxGuid=TEXT, instance=TEXT, instanceId=TEXT), write=True)

# ===== Existing Phase 1-10 tools (fully preserved) =====
tool("get_project", "Read current REAPER project, session, bridge phase, transport-independent status, tempo, track count and regions. Call first.", {})
tool("list_tracks", "List live track GUIDs, MIDI item names, ranges and note counts, FX counts and stored Revolt bindings.", {"trackGuid": TEXT}, ("trackGuid",))
tool("list_results", "Recent job IDs and statuses for the active project, newest first. Includes past sessions.", {"limit": number(1, 100, "integer")}, ("limit",))
tool("get_result", "Read one current-project job by requestId, including arrangement results or mix measurements, proposed changes and rollback status.", dict(requestId=RID))
tool("submit_composition", "Submit a new MIDI composition proposal only. Studio approval required. Preserves project tempo. Use distinct track names and explicit program and channel for Revolt.", dict(composition=SCORE), write=True)
tool("submit_arrangement", "Propose splitting existing MIDI items into named sections and creating REAPER regions. Contiguous absolute QN ranges. Studio approval required.",
     dict(targets=array(obj(ITEM), 1, 128), sections=array(obj(dict(name=TEXT, startQN=QN, endQN=QN)), 1, 64)), write=True)
tool("ensure_instrument", "Immediately add one Revolt VST3i to an eligible track and mute its initial GM messages. Use only on explicit request. Reads RVPS inventory automatically. Wait for awaiting_mcp before binding.", dict(**ITEM, proposalId=TEXT), write=True)
tool("bind_instance", "Persist an existing awaiting_mcp assignment. Verify the one new RVPS instance, rename it with rvps_set_name first if needed. Supply exact current MCP name and ID. Inventory checked automatically.",
     dict(**ITEM, proposalId=TEXT, fxGuid=TEXT, instance=TEXT, instanceId=TEXT), write=True)
tool("analyze_mix", "Start audible Mix Intelligence measurement for 3–60 seconds. Use stopped transport, repeat off and stored Revolt bindings. No tone changes.", MIX, write=True)
tool("optimize_eq_selective", "Measure 2–16 bound tracks, then propose selective EQ. Stop transport and disable repeat. Only after manual Studio approval: two solo-filter tests per eligible track in the full mix, up to two combinations of qualifying cuts, and independent winner confirmation. protected=true excludes a track from cuts. No MIDI, fader or preset changes.", MIX, write=True)
tool("optimize_eq", "Propose an adaptive group EQ test for 2–16 bound tracks. One audible baseline (3–60 s), then only after Studio approval three variants and a repeat of the highest scoring eligible one. No cut stronger than shown. Only a confirmed improvement is committed in one Undo step. Stop transport and disable repeat first. protected=true keeps a reference track unchanged.", MIX, write=True)
tool("propose_eq", "Measure 2–16 bound tracks and propose a joint set of additional MI Cut bell filters, at most one per unprotected track. Audible 3–60 s. Stop transport and disable repeat first. Studio approval required before B. Only an improved, verified set is retained as one Undo action. No preset, MIDI, trim or fader changes.", MIX, write=True)
tool("optimize_mix", "Start audible measurement and request a Revolt correction proposal. No automatic approval. Studio must authorize a test; failed comparisons trigger rollback. Use protected=true to preserve reference voices.", MIX, write=True)


def validate(value, schema, where="arguments"):
    kind = schema["type"]
    if kind == "object":
        require(type(value) is dict, where + " muss ein Objekt sein")
        fields = schema["properties"]
        require(set(value) <= set(fields), where + ": unbekanntes Feld")
        for key in schema["required"]:
            require(key in value, where + "." + key + " fehlt")
        for key, child in value.items():
            validate(child, fields[key], where + "." + key)
    elif kind == "array":
        require(type(value) is list and schema["minItems"] <= len(value) <= schema["maxItems"], where + ": ungültige Liste")
        for i, child in enumerate(value):
            validate(child, schema["items"], f"{where}[{i}]")
    elif kind == "string":
        require(type(value) is str and value.strip() and len(value) <= schema["maxLength"]
                and not re.search(r"[\x00-\x1f]", value) and re.fullmatch(schema.get("pattern", ".*"), value),
                where + ": ungültiger Text oder ID")
    elif kind == "boolean":
        require(type(value) is bool, where + ": Boolean erwartet")
    else:
        require(type(value) in (float, int) and math.isfinite(value) and schema["minimum"] <= value <= schema["maximum"]
                and (kind != "integer" or type(value) is int), where + ": ungültige Zahl")


def read(path):
    require(not path.is_symlink(), "Symbolischer Link abgewiesen")
    with path.open("rb") as f:
        data = f.read(8 * LIMIT + 1)
    require(len(data) <= 8 * LIMIT, "Bridge-Antwort zu groß")
    try:
        return json.loads(data.decode("utf-8"))
    except UnicodeDecodeError:
        return json.loads(data.decode("utf-8", errors="replace"))


def state(root):
    try:
        s = read(root / "state.json")
    except FileNotFoundError:
        raise ValueError("Keine Bridge gefunden. Composition Studio in REAPER starten.") from None
    require(s.get("protocol") == 1 and s.get("phase", 0) >= 4, "Bridge ab Phase 4 erforderlich")
    require(abs(time.time() - s["time"]) <= 5, "Bridge-Status veraltet. Composition Studio öffnen und erneut prüfen.")
    for field in ("regions", "trackList"):
        if s.get(field) == {}:
            s[field] = []
    for row in s["trackList"]:
        if row.get("midiItems") == {}:
            row["midiItems"] = []
        row["totalTakeNotes"] = sum(m["notes"] for m in row["midiItems"])
    return s


def result(root, rid, project):
    validate(rid, RID)
    r = read(root / "results" / (rid + ".json"))
    require(r["requestId"] == rid and r["projectId"] == project, "Ergebnis passt nicht zum aktiven Projekt")
    if r.get("command") in ("optimize_eq", "optimize_eq_selective") and r.get("variants") == {}:
        r["variants"] = []
    if r.get("status") == "read" and isinstance(r.get("detail"), dict):
        for key in ("notes", "controllers", "instruments", "mappings", "bindings", "instances",
                    "catalog", "profileErrors", "plugins", "parameters", "changes", "inlineParams"):
            if r["detail"].get(key) == {}:
                r["detail"][key] = []
    return r


def inventory():
    client = runpy.run_path(str(HERE / "Codex Mix.py"))["Revolt"]()
    try:
        rows = client.inventory()
        text = client.tool("status")
        require("Revolt Patchable Synth" in text and " is reachable." in text and
                len(rows) == text.count('(id "'), "MCP-Inventar unvollständig oder nicht eindeutig")
        require(rows == re.findall(r'"([^"\n]+)" \(id "([^"]+)"\): VST3 in Reaper', text),
                "Revolt-Inventar geändert")
        return rows
    finally:
        client.close()


def prepare(command, q, s):
    rows = {r["trackGuid"]: r for r in s["trackList"]}
    require(len(rows) == len(s["trackList"]), "Mehrdeutige Spur-GUID")
    if command in VST_READ_COMMANDS or command in VST_WRITE_COMMANDS or command == "rebind_rvps":
        require(command in s.get("vstCommands", []), "VST-Befehl nicht verfügbar – Bridge 11.0.0-test.1 in REAPER starten")
        if command in VST_READ_COMMANDS:
            q["mode"] = "read"
            if command == "resolve_rvps_bindings":
                q["live"] = [{"name": name, "id": uid} for name, uid in inventory()]
            elif command == "diff_snapshots":
                require(bool(q.get("snapshotB")) != bool(q.get("live")),
                        "Genau eines von snapshotB oder live=true angeben")
        elif command == "rebind_rvps":
            t = rows[q["trackGuid"]]
            require(t.get("binding") == "stored" and q["fxGuid"] == t.get("fxGuid"),
                    "Kein bestehendes RVPS-Binding auf dieser Spur/FX-GUID")
            require(all(q[k] == t.get(k) for k in ("itemGuid", "proposalId")), "Quell-Item geändert")
            live = inventory()
            require([uid for name, uid in live if name == q["instance"] and uid == q["instanceId"]] == [q["instanceId"]],
                    "Zielinstanz im Live-RVPS-Inventar nicht eindeutig gefunden")
            q["live"] = [{"name": name, "id": uid} for name, uid in live]
        elif command == "propose_param_changes":
            seen = set()
            for c in q["changes"]:
                idx = c["index"]
                require(idx not in seen, f"Doppelter Parameterindex: {idx}")
                seen.add(idx)
                mode = c.get("mode", "absolute")
                if mode == "absolute":
                    require(0.0 <= c["value"] <= 1.0, "Normalisierter Wert muss in [0, 1] liegen")
        elif command == "propose_preset_change":
            require(bool(q.get("presetName")) != (q.get("presetIndex") is not None),
                    "Genau eines von presetName oder presetIndex angeben")
    elif command in ("list_instruments", "propose_instrument_setup"):
        require(command in s.get("instrumentCommands", []), "Bridge Phase 11 erforderlich")
        if command == "list_instruments":
            q["mode"] = "read"
        else:
            require(q["startQN"] < q["endQN"], "Ungültiger QN-Bereich")
    elif command in ("read_midi", "edit_midi", "edit_cc"):
        require(command in s.get("midiCommands", []), "MIDI-Befehl nicht verfügbar – Composition Studio neu starten")
        targets = [q] if command == "read_midi" else q["targets"]
        require(len({t["itemGuid"] for t in targets}) == len(targets), "Doppeltes MIDI-Item")
        require(sum(len(t.get("changes", [])) for t in targets) <= 1024, "Mehr als 1024 Änderungen")
        for t in targets:
            require(any(m["itemGuid"] == t["itemGuid"] for m in rows.get(t["trackGuid"], {}).get("midiItems", [])),
                    "MIDI-Item auf dieser Spur nicht gefunden")
            used = set()
            for c in t.get("changes", []):
                if c["op"] == "insert":
                    fields = ({"controller", "value", "atQN", "channel"} if command == "edit_cc"
                              else {"pitch", "velocity", "startQN", "durationQN"})
                    require("index" not in c and fields <= c.keys(), "Unvollständiges neues MIDI-Ereignis")
                else:
                    require(c["op"] in ("update", "delete") and "index" in c and c["index"] not in used,
                            "Ungültige Operation oder fehlender/doppelter Index")
                    require((c["op"] == "delete") == (len(c) == 2), "Löschen nur mit Index, Änderung mit neuen Werten")
                    used.add(c["index"])
        if command == "read_midi":
            q["mode"] = "read"
    elif command == "submit_composition":
        score = q["composition"]
        names = set()
        count = 0
        for i, t in enumerate(score["tracks"]):
            name = t["name"].strip()
            require(name not in names and "|" not in name and len(name.encode()) <= 120, "Ungültiger oder doppelter Spurname")
            names.add(name)
            t.setdefault("program", 0)
            t.setdefault("channel", i % 16)
            count += len(t["notes"])
            for start, duration, pitch, velocity in t["notes"]:
                require(duration >= .000001 and type(pitch) is int and pitch <= 127 and
                        type(velocity) is int and 1 <= velocity <= 127, "Ungültige MIDI-Note")
        require(count <= 20000, "Mehr als 20000 Noten")
        q["tempoPolicy"] = "preserve"
    elif command == "submit_arrangement":
        prev = None
        for part in q["sections"]:
            require(part["endQN"] > part["startQN"] and (prev is None or prev == part["startQN"]),
                    "Abschnitte müssen lückenlos und aufsteigend sein")
            prev = part["endQN"]
        for t in q["targets"]:
            require(any(m["itemGuid"] == t["itemGuid"] for m in rows[t["trackGuid"]]["midiItems"]),
                    "Item nicht auf der angegebenen Spur")
    elif command in ("ensure_instrument", "bind_instance"):
        t = rows[q["trackGuid"]]
        require(all(q[k] == t.get(k) for k in ("itemGuid", "proposalId")), "Quell-Item geändert")
        if command == "ensure_instrument":
            require(t["eligible"], "Spur nicht für eine neue Instanz geeignet")
            q["before"] = [uid for _, uid in inventory()]
        else:
            require(t.get("binding") == "awaiting_mcp" and q["fxGuid"] == t.get("fxGuid"),
                    "Keine passende offene Bindung")
            live = inventory()
            require([uid for name, uid in live if name == q["instance"]] == [q["instanceId"]], "Name oder ID nicht eindeutig")
            q["after"] = [uid for _, uid in live]
    else:
        require(command in s.get("mixCommands", []) and q["startQN"] < q["endQN"], "Mixauftrag nicht verfügbar")
        if command in ("propose_eq", "optimize_eq", "optimize_eq_selective"):
            require(any(not t.get("protected") for t in q["targets"]), "Alle EQ-Ziele sind geschützt")
        seen = set()
        for t in q["targets"]:
            row = rows[t["trackGuid"]]
            require(row.get("binding") == "stored" and t["instanceId"] not in seen and
                    all(t[k] == row.get(k) for k in ("fxGuid", "instance", "instanceId")), "Veraltete oder doppelte Bindung")
            seen.add(t["instanceId"])


def submit(root, command, args):
    rid = args.get("requestId") or uuid.uuid4().hex
    q = dict(args, requestId=rid, protocol=1, command=command, mode="proposal")
    project = q["projectId"]
    def check():
        s = state(root)
        require(s["projectId"] == project and s["session"] == q["session"], "Projekt oder Sitzung geändert. cs_get_project erneut lesen.")
        is_read = command in ("read_midi", "list_instruments", *VST_READ_COMMANDS)
        require(s["status"] == "idle" or (is_read and s["status"] == "pending"), "Studio belegt: " + s["status"])
        require(not (root / "request.json").exists() and not (root / "processing.json").exists(), "Bridge verarbeitet einen Auftrag")
        require(not (root / "results" / (rid + ".json")).exists(), "ID bereits verwendet. cs_get_result abrufen.")
        return s
    with (root / ".mcp.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        prepare(command, q, check())
        check()
        q["expires"] = int(time.time()) + 40
        raw = json.dumps(q, ensure_ascii=False, allow_nan=False, separators=(",", ":")).encode()
        require(len(raw) <= LIMIT, "Auftrag größer als 1 MiB")
        with tempfile.NamedTemporaryFile(dir=root, delete=False) as f:
            tmp = Path(f.name)
            try:
                f.write(raw)
                f.flush()
                os.fsync(f.fileno())
                os.link(tmp, root / "request.json")
            finally:
                tmp.unlink(missing_ok=True)
        for _ in range(35):
            time.sleep(.1)
            if (root / "results" / (rid + ".json")).is_file():
                return result(root, rid, project)
    return dict(status="submitted", requestId=rid, projectId=project,
                hint="Antwort ausstehend. cs_get_result abfragen, nicht erneut senden.")


def call(name, args, root=ROOT):
    require(name in TOOLS, "Unbekanntes Werkzeug")
    validate(args, TOOLS[name]["inputSchema"])
    if name in ("cs_read_midi", "cs_list_instruments", *("cs_" + c for c in VST_READ_COMMANDS)) or not TOOLS[name]["annotations"]["readOnlyHint"]:
        return submit(root, name[3:], args)
    s = state(root)
    if name == "cs_get_project":
        return dict(serverVersion=VERSION, **{k: v for k, v in s.items() if k != "trackList"})
    if name == "cs_list_tracks":
        tracks = [t for t in s["trackList"] if args.get("trackGuid", t["trackGuid"]) == t["trackGuid"]]
        require(tracks or not args, "Spur fehlt")
        return dict(projectId=s["projectId"], session=s["session"], tracks=tracks)
    if name == "cs_get_result":
        rid = args["requestId"]
        try:
            return result(root, rid, s["projectId"])
        except FileNotFoundError:
            for filename in ("request.json", "processing.json"):
                try:
                    pending = read(root / filename)
                except FileNotFoundError:
                    continue
                if pending.get("projectId") == s["projectId"] and pending.get("requestId") == rid:
                    return dict(status="submitted", requestId=rid, projectId=s["projectId"])
            raise ValueError("Keine Antwort zu dieser ID. Status prüfen, nicht automatisch erneut senden.") from None
    jobs = []
    for f in (root / "results").glob("*.json"):
        if not re.fullmatch("[a-f0-9]{32}", f.stem) or f.is_symlink():
            continue
        try:
            r = read(f)
        except (ValueError, OSError):
            continue
        if not isinstance(r, dict) or not isinstance(r.get("time"), (int, float)):
            continue
        if r.get("projectId") == s["projectId"] and r.get("requestId") == f.stem:
            jobs.append({k: r[k] for k in ("requestId", "status", "command", "time", "proposalId") if k in r})
    jobs.sort(key=lambda j: j["time"], reverse=True)
    return dict(projectId=s["projectId"], results=jobs[:args.get("limit", 12)])


def serve():
    initialized = False
    def send(data):
        print(json.dumps(data, ensure_ascii=True, allow_nan=False, separators=(",", ":")), flush=True)
    for line in sys.stdin.buffer:
        response = {"jsonrpc": "2.0", "id": None}
        try:
            msg = json.loads(line)
            if not isinstance(msg, dict) or msg.get("jsonrpc") != "2.0" or not isinstance(msg.get("method"), str):
                send(dict(response, error=dict(code=-32600, message="Invalid Request")))
                continue
            if "id" not in msg:
                continue
            response["id"] = msg["id"]
            method = msg["method"]
            p = msg.get("params", {})
            if not isinstance(p, dict):
                send(dict(response, error=dict(code=-32602, message="Invalid params")))
                continue
            if method == "initialize":
                version = p.get("protocolVersion")
                answer = {"protocolVersion": version if version in VERSIONS else VERSIONS[0],
                          "capabilities": {"tools": {"listChanged": False}},
                          "serverInfo": {"name": "composition-studio", "version": VERSION},
                          "instructions": "Read cs_get_project first. Never auto-approve Studio proposals. Use cs_get_result for asynchronous work."}
                initialized = True
            elif method == "ping":
                answer = {}
            elif not initialized:
                send(dict(response, error=dict(code=-32002, message="Initialize first")))
                continue
            elif method == "tools/list":
                answer = {"tools": list(TOOLS.values())}
            elif method == "tools/call":
                try:
                    value = call(p["name"], p.get("arguments", {}))
                    error = value.get("status") in ("rejected", "failed", "restore_failed", "unconfirmed", "interrupted")
                    answer = dict(content=[dict(type="text", text=json.dumps(value, ensure_ascii=False, allow_nan=False))],
                                  structuredContent=value, isError=error)
                except (ValueError, TypeError, KeyError, OSError, RuntimeError, OverflowError) as exc:
                    answer = dict(content=[dict(type="text", text=str(exc)[:500])], isError=True)
            else:
                send(dict(response, error=dict(code=-32601, message="Method not found")))
                continue
            send(dict(response, result=answer))
        except (json.JSONDecodeError, UnicodeError, RecursionError):
            send(dict(response, error=dict(code=-32700, message="Parse error")))
        except Exception as exc:
            send(dict(response, error=dict(code=-32603, message=str(exc)[:250])))


if __name__ == "__main__":
    serve()
