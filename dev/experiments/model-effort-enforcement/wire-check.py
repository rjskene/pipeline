#!/usr/bin/env python3
"""Ground truth: is the effort a transcript and a hook report the effort that was sent?

Usage: wire-check.py <empty scratch folder>

Starts a stand-in for the API on localhost, which answers by itself and forwards nothing,
and runs one headless session against it with a made-up key and an empty HOME. The answer
to the session's first request dispatches one stub agent per case below. Each request's
`model` and `output_config.effort` are then compared with what the subagent's transcript
and the SubagentStop hook recorded for it. Prints one tab-separated row per case.
"""
import glob
import json
import os
import re
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

CASES = [("opus", e) for e in ("low", "medium", "high", "xhigh", "max")] + [
    ("fable", "high"), ("haiku", "low"), ("haiku", "high"), ("sonnet", "medium"),
    ("opus", None), ("fable", None), (None, None)]
wire = {}


class Api(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def reply(self, body, kind):
        self.send_response(200)
        self.send_header("content-type", kind)
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        self.reply(b"{}", "application/json")

    do_HEAD = do_GET

    def do_POST(self):
        req = json.loads(self.rfile.read(int(self.headers.get("content-length") or 0)) or b"{}")
        if "messages" not in req or "count_tokens" in self.path:
            return self.reply(b'{"input_tokens": 10}', "application/json")
        first = json.dumps(req["messages"][:1])
        case = re.search(r"WIRE-CASE (\d+)", first)
        blocks = [{"type": "text", "text": "ok"}]
        if case:
            wire[int(case.group(1))] = (req.get("model"),
                                        (req.get("output_config") or {}).get("effort"))
        elif "START-WIRE-CHECK" in first and "tool_result" not in json.dumps(req["messages"]) \
                and any(t.get("name") == "Agent" for t in req.get("tools") or []):
            blocks = []
            for i, (model, effort) in enumerate(CASES):
                call = {"description": "case %d" % i, "prompt": "WIRE-CASE %d" % i,
                        "subagent_type": "wire:echo", "run_in_background": False}
                call.update({k: v for k, v in (("model", model), ("effort", effort)) if v})
                blocks.append({"type": "tool_use", "id": "toolu_wire%04d" % i, "name": "Agent",
                               "input": call})
        self.answer(req, blocks)

    def answer(self, req, blocks):
        stop = "tool_use" if blocks[0]["type"] == "tool_use" else "end_turn"
        msg = {"id": "msg_%s" % os.urandom(6).hex(), "type": "message", "role": "assistant",
               "model": req.get("model"), "content": [], "stop_reason": None,
               "stop_sequence": None, "usage": {"input_tokens": 10, "output_tokens": 1}}
        if not req.get("stream"):
            msg.update(content=blocks, stop_reason=stop)
            return self.reply(json.dumps(msg).encode(), "application/json")
        events = [{"type": "message_start", "message": msg}]
        for i, block in enumerate(blocks):
            if block["type"] == "text":
                empty, delta = {"type": "text", "text": ""}, {"type": "text_delta", "text": block["text"]}
            else:
                empty = dict(block, input={})
                delta = {"type": "input_json_delta", "partial_json": json.dumps(block["input"])}
            events += [{"type": "content_block_start", "index": i, "content_block": empty},
                       {"type": "content_block_delta", "index": i, "delta": delta},
                       {"type": "content_block_stop", "index": i}]
        events += [{"type": "message_delta", "delta": {"stop_reason": stop, "stop_sequence": None},
                    "usage": {"output_tokens": 5}}, {"type": "message_stop"}]
        self.reply("".join("event: %s\ndata: %s\n\n" % (e["type"], json.dumps(e))
                           for e in events).encode(), "text/event-stream")


def main():
    top = Path(sys.argv[1]).resolve()
    repo, home, plugin = top / "repo", top / "home", top / "plugin"
    for d in (repo, home, plugin / ".claude-plugin", plugin / "agents", plugin / "hooks"):
        d.mkdir(parents=True)
    subprocess.run(["git", "init", "-q", str(repo)], check=True)
    (plugin / ".claude-plugin/plugin.json").write_text('{"name": "wire", "version": "0.0.0"}')
    (plugin / "agents/echo.md").write_text(
        "---\nname: echo\ndescription: Stub\ntools: Read\n---\nReply with exactly: ok\n")
    (plugin / "hooks/hooks.json").write_text(json.dumps({"hooks": {"SubagentStop": [{"hooks": [
        {"type": "command", "command": "cat > '%s'/stop-$$.json" % top}]}]}}))
    server = ThreadingHTTPServer(("127.0.0.1", 0), Api)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    env = {"HOME": str(home), "PATH": os.environ["PATH"], "TERM": "dumb",
           "ANTHROPIC_API_KEY": "sk-ant-not-a-real-key",
           "ANTHROPIC_BASE_URL": "http://127.0.0.1:%d" % server.server_port,
           "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"}
    with open(top / "out.json", "w") as out, open(top / "err.txt", "w") as err:
        subprocess.run(["claude", "-p", "START-WIRE-CHECK", "--model", "opus", "--effort", "medium",
                        "--plugin-dir", str(plugin), "--allowedTools", "Agent",
                        "--output-format", "json"],
                       cwd=repo, env=env, stdin=subprocess.DEVNULL, stdout=out, stderr=err, timeout=300)
    hook = {}
    for f in glob.glob(str(top / "stop-*.json")):
        d = json.load(open(f))
        hook[d.get("agent_id")] = (d.get("model"), (d.get("effort") or {}).get("level"))
    seen = {}
    for f in glob.glob(str(home / ".claude/projects/*/*/subagents/agent-*.jsonl")):
        text = open(f).read()
        case = re.search(r"WIRE-CASE (\d+)", text)
        if case:
            lines = [json.loads(line) for line in text.splitlines()]
            pairs = {(e["message"].get("model"), e.get("effort")) for e in lines if e.get("type") == "assistant"}
            seen[int(case.group(1))] = (sorted(pairs, key=str), hook.get(Path(f).stem[len("agent-"):]))
    print("asked\tsent\ttranscript\thook")
    for i, asked in enumerate(CASES):
        script, stop = seen.get(i, ([], None))
        show = lambda p: "/".join(str(x or "-") for x in p) if p else "none"
        print("%s\t%s\t%s\t%s" % (show(asked), show(wire.get(i)), " ".join(map(show, script)) or "none", show(stop)))


main()
