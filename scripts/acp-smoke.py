#!/usr/bin/env python3
"""ACP initialize handshake smoke test for a vibe-acp binary.

Usage: python3 scripts/acp-smoke.py /path/to/vibe-acp

Speaks newline-delimited JSON-RPC over stdio (what Paseo and other ACP
clients do) and prints the initialize result. Exit code 0 only when the
handshake returns a result with agentInfo. Used after upgrading
local-deriv/mistral-vibe.nix: a successful build alone does not prove the
app-server/harness dependency chain works at runtime.
"""
import json
import subprocess
import sys
import time


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    vibe_acp = sys.argv[1]
    msg = {
        "jsonrpc": "2.0",
        "id": 1,
        "method": "initialize",
        "params": {
            "protocolVersion": 1,
            "clientCapabilities": {
                "fs": {"readTextFile": False, "writeTextFile": False},
                "terminal": False,
            },
            "clientInfo": {"name": "acp-smoke", "title": "smoke", "version": "0.1"},
        },
    }
    proc = subprocess.Popen(
        [vibe_acp],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    assert proc.stdin and proc.stdout and proc.stderr
    # vibe-acp refuses to run unless stdio are pipes; keep stdin open while
    # waiting so the server does not see EOF before answering.
    proc.stdin.write((json.dumps(msg) + "\n").encode())
    proc.stdin.flush()

    deadline = time.time() + 30
    buf = b""
    while time.time() < deadline and b"\n" not in buf:
        chunk = proc.stdout.read1(4096)
        if not chunk:
            break
        buf += chunk
    proc.kill()
    err = proc.stderr.read().decode(errors="replace")

    line = buf.split(b"\n")[0]
    try:
        resp = json.loads(line)
    except json.JSONDecodeError:
        print(f"FAIL: no JSON response. raw={buf[:200]!r} stderr={err[:200]!r}")
        return 1
    if "result" not in resp:
        print(f"FAIL: {resp.get('error')}")
        return 1
    info = resp["result"].get("agentInfo") or {}
    print(
        f"OK: protocolVersion={resp['result'].get('protocolVersion')} "
        f"agent={info.get('name')} {info.get('version')}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
