"""MCP protocol & schema compatibility test for Composition Studio MCP 11.0.0-test.1."""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
MCP_PATH = HERE / "Composition Studio MCP.py"


def send(proc, msg):
    proc.stdin.write((json.dumps(msg) + "\n").encode("utf-8"))
    proc.stdin.flush()
    line = proc.stdout.readline().decode("utf-8")
    assert line, f"No response for {msg}"
    return json.loads(line)


def main():
    proc = subprocess.Popen(
        [sys.executable, "-IB", str(MCP_PATH)],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    try:
        # 1. Calling tools/list before initialize must return -32002
        pre = send(proc, {"jsonrpc": "2.0", "id": 0, "method": "tools/list"})
        assert pre["error"]["code"] == -32002, pre

        # 2. Initialize
        init = send(proc, {
            "jsonrpc": "2.0", "id": 1, "method": "initialize",
            "params": {"protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "test", "version": "1.0"}}
        })
        assert init["result"]["serverInfo"]["name"] == "composition-studio"
        assert init["result"]["serverInfo"]["version"] == "11.0.0-test.1"

        # 3. tools/list contains all legacy + new Phase 11 universal VST tools
        tl = send(proc, {"jsonrpc": "2.0", "id": 2, "method": "tools/list"})
        names = {t["name"] for t in tl["result"]["tools"]}
        expected_legacy = {
            "cs_get_project", "cs_list_tracks", "cs_list_results", "cs_get_result",
            "cs_submit_composition", "cs_submit_arrangement", "cs_ensure_instrument",
            "cs_bind_instance", "cs_read_midi", "cs_edit_midi", "cs_edit_cc",
            "cs_analyze_mix", "cs_optimize_mix", "cs_propose_eq", "cs_optimize_eq",
            "cs_optimize_eq_selective", "cs_list_instruments", "cs_propose_instrument_setup",
        }
        expected_vst = {
            "cs_list_plugins", "cs_list_parameters", "cs_snapshot_plugin",
            "cs_diff_snapshots", "cs_list_presets", "cs_propose_param_changes",
            "cs_propose_restore_snapshot", "cs_propose_preset_change",
            "cs_resolve_rvps_bindings", "cs_rebind_rvps",
        }
        missing = (expected_legacy | expected_vst) - names
        assert not missing, f"Missing MCP tools: {missing}"

        # 4. Schema validation rejects invalid tool call arguments cleanly
        bad_param = send(proc, {
            "jsonrpc": "2.0", "id": 3, "method": "tools/call",
            "params": {"name": "cs_propose_param_changes", "arguments": {"badKey": 123}}
        })
        assert bad_param["result"]["isError"] is True

        # 5. Ping works
        ping = send(proc, {"jsonrpc": "2.0", "id": 4, "method": "ping"})
        assert ping["result"] == {}

        print(f"PASS: MCP 11.0.0-test.1 protocol check passed ({len(names)} tools verified, legacy + universal VST).")
    finally:
        proc.terminate()
        proc.wait(timeout=5)


if __name__ == "__main__":
    main()
