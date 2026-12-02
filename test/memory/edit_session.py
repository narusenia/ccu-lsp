#!/usr/bin/env python3
"""Long editing session against the built server (REQ-CORE-005): memory must stay flat.

Opens a standard library file, applies EDITS incremental didChange edits (typing and deleting
inside a function body, and a top-level function with a new name each time) with a hover and a
completion every 10 edits and a save (c3c run) every 100, and samples the server's memory: live malloc bytes from `heap` on
macOS, else resident memory (`ps -o rss`).
Fails when memory grows by more than HEAP_LIMIT_KB / RSS_LIMIT_KB between the first and the last quarter of the session.

Usage: edit_session.py <server binary> <stdlib dir> [edits]
"""
import json, os, re, subprocess, sys, threading, time

HEAP_LIMIT_KB = 64     # live malloc bytes are exact: a leak of a few hundred bytes per edit shows
RSS_LIMIT_KB = 2048    # resident memory moves with the allocator's caching


def frame(msg):
    body = json.dumps(msg).encode()
    return b"Content-Length: %d\r\n\r\n%s" % (len(body), body)


def drain(out, replies):
    while True:
        length = None
        while True:
            line = out.readline()
            if not line:
                return
            line = line.strip()
            if not line:
                break
            if line.lower().startswith(b"content-length:"):
                length = int(line.split(b":")[1])
        msg = json.loads(out.read(length))
        if "id" in msg:
            replies.add(msg["id"])


def rss_kb(pid):
    return int(subprocess.check_output(["ps", "-o", "rss=", "-p", str(pid)]).strip())


def heap_kb(pid):
    """Live malloc bytes from macOS `heap`, or None elsewhere."""
    try:
        out = subprocess.check_output(["heap", str(pid)], stderr=subprocess.DEVNULL, text=True)
    except (OSError, subprocess.CalledProcessError):
        return None
    m = re.search(r"All zones: \d+ nodes \((\d+) bytes\)", out)
    return int(m.group(1)) // 1024 if m else None


def main():
    server, stdlib = sys.argv[1], sys.argv[2]
    edits = int(sys.argv[3]) if len(sys.argv) > 3 else 2000
    path = os.path.join(stdlib, "collections", "list.c3")
    text = open(path).read()
    uri = "file://" + path
    lines = text.split("\n")
    # A line inside a function body: the one after `fn void List.push(`'s opening brace.
    body = next(i for i, l in enumerate(lines) if l.startswith("fn void List.push(")) + 2
    env = dict(os.environ, CCU_LSP_LOG="error")
    proc = subprocess.Popen([server], stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=env)
    replies = set()
    threading.Thread(target=drain, args=(proc.stdout, replies), daemon=True).start()
    seq = [0]

    def send(method, params, request=False):
        msg = {"jsonrpc": "2.0", "method": method, "params": params}
        if request:
            seq[0] += 1
            msg["id"] = seq[0]
        proc.stdin.write(frame(msg))
        proc.stdin.flush()
        return seq[0]

    def wait(rid):
        deadline = time.time() + 10
        while rid not in replies:
            if time.time() > deadline:
                sys.exit("no reply to request %d" % rid)
            time.sleep(0.001)

    def change(version, sl, sc, el, ec, new):
        send("textDocument/didChange", {"textDocument": {"uri": uri, "version": version},
             "contentChanges": [{"range": {"start": {"line": sl, "character": sc}, "end": {"line": el, "character": ec}}, "text": new}]})

    td = {"uri": uri}
    wait(send("initialize", {"capabilities": {}, "initializationOptions": {"stdlibPath": stdlib, "diagnostics": {"onSave": True}}}, True))
    send("initialized", {})
    send("textDocument/didOpen", {"textDocument": {"uri": uri, "languageId": "c3", "version": 1, "text": text}})
    samples = []
    version = 1

    def sample(i):
        # A reply means every edit before it was handled.
        wait(send("textDocument/hover", {"textDocument": td, "position": {"line": 0, "character": 0}}, True))
        samples.append((i, rss_kb(proc.pid), heap_kb(proc.pid)))

    for i in range(edits):
        version += 1
        step = i % 4
        if step == 0:   # type a statement in the body
            change(version, body, 0, body, 0, "\tself.len += 1;\n")
        elif step == 1:   # delete it
            change(version, body, 0, body + 1, 0, "")
        elif step == 2:   # a top-level function with a new name
            change(version, 0, 0, 0, 0, "fn void edit_%d() {}\n" % i)
        else:
            change(version, 0, 0, 1, 0, "")
        if i % 10 == 9:
            wait(send("textDocument/hover", {"textDocument": td, "position": {"line": body - 2, "character": 10}}, True))
            wait(send("textDocument/completion", {"textDocument": td, "position": {"line": body, "character": 1}}, True))
        if i % 100 == 50:   # c3c runs on the diagnostics thread (missing c3c: one warning)
            send("textDocument/didSave", {"textDocument": td})
        if i % (edits // 20) == 0:
            sample(i)
    sample(edits)
    wait(send("shutdown", None, True))
    send("exit", None)
    proc.wait(timeout=10)
    for i, kb, heap in samples:
        print("edit %5d  rss %7d KB  heap %s" % (i, kb, "%d KB" % heap if heap is not None else "-"))
    key = 2 if samples[0][2] is not None else 1
    what, limit = ("heap", HEAP_LIMIT_KB) if key == 2 else ("rss", RSS_LIMIT_KB)
    quarter = len(samples) // 4
    first = max(s[key] for s in samples[:quarter])
    last = max(s[key] for s in samples[-quarter:])
    print("max %s: first quarter %d KB, last quarter %d KB, growth %d KB (limit %d KB)" % (what, first, last, last - first, limit))
    if proc.returncode != 0:
        sys.exit("server exited with %d" % proc.returncode)
    if last - first > limit:
        sys.exit("memory grows over the session")


main()
