"""One local, bounded Revolt MCP session per Studio optimization. No preset writes."""
import json
import math
import os
from pathlib import Path
import re
import select
import subprocess
import sys
import time

SERVER = "/Applications/RevoltPatchableSynth.app/Contents/MacOS/RevoltPatchableSynth"


def require(ok, message):
    if not ok:
        raise ValueError(message)


class Revolt:
    def __init__(self):
        self.proc = subprocess.Popen([SERVER, "--mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                     stderr=subprocess.DEVNULL, bufsize=0)
        self.seq = 0
        self.buffer = b""
        try:
            self.rpc("initialize", {"protocolVersion": "2024-11-05", "capabilities": {},
                                    "clientInfo": {"name": "CompositionStudio", "version": "4"}})
            self.rpc("notifications/initialized", {}, notify=True)
        except Exception:
            self.close()
            raise

    def close(self):
        self.proc.stdin.close()
        try:
            self.proc.wait(timeout=2)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait()

    def rpc(self, method, params, notify=False):
        self.seq += 1
        msg = dict(jsonrpc="2.0", method=method, params=params)
        if not notify:
            msg["id"] = self.seq
        self.proc.stdin.write(json.dumps(msg).encode() + b"\n")
        if notify:
            return
        deadline = time.monotonic() + 10
        while True:
            while b"\n" not in self.buffer:
                require(select.select([self.proc.stdout], [], [], max(0, deadline-time.monotonic()))[0],
                        "MCP-Zeitlimit")
                chunk = os.read(self.proc.stdout.fileno(), 65536)
                require(chunk and len(self.buffer) < 4000000, "Ungültige MCP-Antwort")
                self.buffer += chunk
            line, self.buffer = self.buffer.split(b"\n", 1)
            reply = json.loads(line)
            if reply.get("id") == self.seq:
                require("result" in reply, str(reply.get("error"))[:240])
                return reply["result"]

    def tool(self, name, **args):
        reply = self.rpc("tools/call", {"name": "rvps_"+name, "arguments": args})
        text = "\n".join(x["text"] for x in reply["content"] if x.get("type") == "text")
        require(not reply.get("isError"), text[:220])
        return text

    def inventory(self):
        text = self.tool("status")
        return re.findall(r'"([^"\n]+)" \(id "([^"]+)"\): VST3 in Reaper', text)

    def sound(self, track):
        name, uid = track["instance"], track["instanceId"]
        inventory = self.inventory()
        require([i for n,i in inventory if n == name] == [uid], "MCP-Zuordnung geändert: "+name)
        text = self.tool("get_sound", instance=uid)
        require('id "'+uid+'"' in text, "Instanz nicht bestätigt")
        return json.JSONDecoder().raw_decode(text[text.index("{"):])[0]

    def set(self, track, values):
        self.tool("set_parameters", instance=track["instanceId"],
                  changes=[dict(uid=k, value=v) for k,v in values.items()])


def values(patch):
    result = {}
    if "volume" in patch.get("global", {}):
        result["volume"] = patch["global"]["volume"]
    filt = patch.get("filter", {}).get("1", {})
    if filt.get("type") in ("lp12", "lp24") and "freq" in filt:
        result["flt1freq"] = filt["freq"]
    rev = patch.get("fx", {}).get("reverb", {})
    if "mix" in rev:
        result["rvbMix"] = rev["mix"]
    return result


def propose(mcp, report):
    plan = []
    # Preserve the other voices as references, instead of trimming every track.
    for cut in sorted(report["cuts"], key=lambda c: c["gain_db"]):
        track = report["tracks"][cut["id"]]
        if track["protected"] or track["rmsDb"] < -65:
            continue
        patch = mcp.sound(track)
        old = values(patch)
        new = {}
        # Reduce excessive energy. Never raise gain or open a filter automatically.
        if old.get("volume", -100) >= -48:
            new["volume"] = old["volume"] - (2 if cut["gain_db"] <= -2.5 else 1)
        if cut["hz"] >= 1000 and old.get("flt1freq", 0) >= 300:
            new["flt1freq"] = round(old["flt1freq"] * .91)
        if cut["hz"] >= 250 and old.get("rvbMix", 0) >= 8:
            new["rvbMix"] = old["rvbMix"] - 2
        if new:
            require(all(math.isfinite(x) for x in new.values()), "Ungültiger Parameter")
            plan.append(dict(track=track, hz=cut["hz"], id=cut["id"],
                             before={k:old[k] for k in new}, after=new, patch=patch))
            break
    return plan


def matches(patch, expected):
    actual = values(patch)
    return all(k in actual and abs(actual[k]-v) < .01 for k,v in expected.items())


def restore(mcp, changed):
    failures = []
    for row in reversed(changed):
        try:
            track = row["track"]
            now = values(mcp.sound(track))
            restore_values = {}
            for k,v in row["after"].items():
                if abs(now[k]-v)<.01:
                    restore_values[k] = row["before"][k]
                elif abs(now[k]-row["before"][k])>=.01:
                    failures.append(track["instance"]+" "+k)
            if restore_values:
                mcp.set(track, restore_values)
                require(matches(mcp.sound(track), restore_values), "Rücklesen fehlgeschlagen")
        except Exception as exc:
            failures.append(row["track"]["instance"]+" "+str(exc))
    return failures


def run(stem):
    def path(suffix):
        return Path(str(stem)+"."+suffix)

    def send(key, data):
        tmp = path(key+".tmp")
        tmp.write_text(json.dumps(data, allow_nan=False, ensure_ascii=False))
        tmp.replace(path(key))

    def wait(key, timeout):
        until = time.monotonic()+timeout
        while time.monotonic() < until:
            if path("abort").exists():
                return False
            if path(key).exists():
                return True
            time.sleep(.15)
        return False

    mcp, changed = None, []
    status, why = "failed", ""
    try:
        job = json.loads(path("input").read_text())
        require(not any(path(k).exists() for k in ("approve","keep","abort","done","changed","plan")),
                "Bereits verwendeter Mixauftrag")
        mcp = Revolt()
        plan = propose(mcp, job)
        if not plan:
            status = "unchanged"
            return
        send("plan", [{k:v for k,v in x.items() if k != "patch"} for x in plan])
        if not wait("approve", 180):
            status = "discarded"
            return
        for row in plan:
            track = row["track"]
            require(not path("abort").exists() and mcp.sound(track)==row["patch"],
                    "Klang seit Vorschau geändert oder abgebrochen")
            changed.append(row)
            mcp.set(track, row["after"])
            require(matches(mcp.sound(track), row["after"]), "Parameter nicht bestätigt")
        send("changed", {"verified": True})
        if wait("keep", 100):
            for row in plan:
                require(matches(mcp.sound(row["track"]), row["after"]), "Klang nach Messung verändert")
            changed.clear()
            status = "applied"
        else:
            status = "restored"
    except Exception as exc:
        why = str(exc)[:400]
    finally:
        failures = restore(mcp, changed) if changed else []
        send("done", {"status": "restore_failed" if failures else status, "reason": why, "failures": failures})
        if mcp:
            mcp.close()


if __name__ == "__main__":
    stem = Path(sys.argv[1])
    require(re.fullmatch("[a-f0-9]{32}",stem.name), "Ungültige ID")
    run(stem)
