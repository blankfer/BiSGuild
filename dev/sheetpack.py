"""The CLA and RPB sheets, packed for the game (Arn, 23 Dec 2026: "we can weave this into bis guild").

The guild bot runs the RCE sheets (made by Shariva, Forever version by Bl4ut0, https://bl4ut0.dev/rce/) and keeps the FINISHED tables as
JSON, two files a raid: <key>-cla.json and <key>-rpb.json. This turns them into one Lua file for Core/Sheets.lua. No script
of theirs is in here or in the file, only the tables.

    python sheetpack.py DONE_DIR OUT/Sheets.lua "<guild name>" [report code ...]     codes = newest first (default: by date made)

Or from the bot:  import sheetpack; sheetpack.write(done_dir, out_path, guild, codes)

BiSGuildSheets = { v = 1, at, guild, sets = { { code, zone, made, cla = { { n = "gear issues", z = "<text>" }, ... }, rpb = ... } } }
z = base64(zlib(JSON)); the client opens it with C_EncodingUtil, one sheet at a time, only when somebody looks at it. The JSON:
  f = {frozen rows, frozen columns}   c = column widths   r = row heights (px)   m = merges {r1, c1, r2, c2}
  s = styles { b = ground, c = ink, z = px, h = "c"|"r", v = "t"|"m", w = 1 (wraps), e = right line, g = bottom line }
  t = rows of cells: a number = an empty cell of that style; { style, text [, note] }        (styles count from 1)
  d = the legend boxes { x, y, w, h, ground, text, px } on the page
A report split by raid (code_hyjal-summit) goes in as its raids; the whole report only when it was not split.
"""
import base64
import glob
import hashlib
import json
import os
import re
import sys
import time
import zlib

MAX_SETS = 8
ICON = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:0|t"
# signs the game's font has no letter for
SIGNS = {"\u2716": ICON % 7, "\u2620": ICON % 8, "\u2714": "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t",
         "\u2705": "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t", "\u26a0": "|cffcc7a00!|r", "\u2300": "\u00d8", "\ufe0f": ""}


def text(s):
    s = str(s).replace("\r", "").replace("|", "||")
    for a, b in SIGNS.items():
        s = s.replace(a, b)
    return s


def _hex(c, d=None):
    m = re.fullmatch(r"#([0-9a-fA-F]{6})", c or "")
    return m[1].lower() if m else d


def style(s):
    o = {"b": _hex(s.get("bg"), "ffffff"), "c": _hex(s.get("fc"), "000000"), "z": round((s.get("sz") or 10) * 4 / 3, 1)}
    if s.get("ha") in ("center", "right"):
        o["h"] = s["ha"][0]
    if s.get("va") in ("top", "middle"):
        o["v"] = s["va"][0]
    if s.get("w"):
        o["w"] = 1
    bd = s.get("bd") or {}
    for side, k in (("r", "e"), ("b", "g")):
        if bd.get(side) and _hex(bd[side][1]):
            o[k] = _hex(bd[side][1])
    return o


def cell(c):
    ex = c[2] if len(c) > 2 else {}
    if ex.get("r"):
        t = "".join(f"|cff{_hex(st.get('fc'))}{text(q)}|r" if _hex(st.get("fc")) else text(q) for q, st in ex["r"])
    elif "c" in ex:
        t = "[x]" if ex["c"] else "[ ]"
    else:
        t = text(c[0])
    if ex.get("n"):
        return [c[1] + 1, t, text(ex["n"])]
    return [c[1] + 1, t] if t else c[1] + 1


def sheet(sh):
    rows = [[cell(c) for c in r] for r in sh["cells"]]
    last = max((i for i, r in enumerate(rows) if any(isinstance(c, list) for c in r)), default=0) + 1     # blank rows at the end
    rows = rows[:max(last, sh["frozen"][0], 1)]
    X, Y = [0], [0]
    for w in sh["cols"]:
        X.append(X[-1] + w)
    for h in sh["rows"]:
        Y.append(Y[-1] + h)
    boxes = [[round(X[d["col"] - 1] + d["dx"] + q[0]), round(Y[d["row"] - 1] + d["dy"] + q[1]), round(q[2]), round(q[3]),
              _hex(q[4], "ffffff"), text(q[5]), round(q[6] * 4 / 3, 1)] for d in sh.get("draw") or [] for q in d["sh"]]
    return {"f": sh["frozen"], "c": sh["cols"], "r": sh["rows"][:len(rows)], "s": [style(s) for s in sh["styles"]], "t": rows,
            "m": [[a, b, min(c, len(rows)), min(d, len(sh["cols"]))] for a, b, c, d in sh["merges"] if a <= len(rows)], "d": boxes}


def pack(o):
    raw = json.dumps(o, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    return base64.b64encode(zlib.compress(raw, 9)).decode("ascii")


def _s(x):
    out = "".join("\\" + ch if ch in '"\\' else "\\%03d" % ord(ch) if ord(ch) < 32 else ch for ch in str(x))
    return f'"{out}"'


def body(done, guild, codes=None):
    """The file's text without its date. Sets: the newest codes first, a split report as its raids."""
    files = {}
    for p in glob.glob(os.path.join(done, "*-cla.json")):
        key = os.path.basename(p)[:-9]
        if os.path.exists(os.path.join(done, key + "-rpb.json")):
            files.setdefault(key.split("_")[0], []).append(key)
    age = lambda c: -max(os.path.getmtime(os.path.join(done, k + "-cla.json")) for k in files[c])
    order = [c for c in dict.fromkeys(codes) if c in files] if codes else sorted(files, key=age)
    sets = []
    for code in order:
        split = sorted(k for k in files[code] if "_" in k)
        for key in split or [code]:
            if len(sets) >= MAX_SETS:
                break
            got = {}
            for kind in ("cla", "rpb"):
                with open(os.path.join(done, f"{key}-{kind}.json"), encoding="utf-8") as f:
                    got[kind] = json.load(f)
            d = got["cla"]
            tabs = lambda kind: ",\n    ".join(f'{{ n = {_s(sh["name"])}, z = "{pack(sheet(sh))}" }}' for sh in got[kind]["sheets"])
            sets.append(f'  {{ code = {_s(code)}, zone = {_s(d.get("zone") or "")}, made = {int((d.get("made") or 0) / 1000)},\n'
                        f'   cla = {{\n    {tabs("cla")} }},\n   rpb = {{\n    {tabs("rpb")} }} }}')
    return f"{{ v = 1, guild = {_s(guild)}, sets = {{\n" + ",\n".join(sets) + " },", len(sets)


def write(done, out, guild, codes=None):
    """Writes `out` only when the tables changed. Returns 'none', 'same' or the size written."""
    text_, n = body(done, guild, codes)
    if not n:
        return "none"
    head = f"-- BiSGuildSheets {hashlib.sha256(text_.encode()).hexdigest()[:16]}"
    try:
        with open(out, encoding="utf-8") as f:
            if f.readline().strip() == head:
                return "same"
    except OSError:
        pass
    full = (f"{head}\n-- the RCE sheets' finished tables (made by Shariva, Forever version by Bl4ut0, https://bl4ut0.dev/rce/), for Core/Sheets.lua\n"
            f"BiSGuildSheets = {text_} at = {int(time.time())} }}\n")
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    with open(out + ".tmp", "w", encoding="utf-8", newline="\n") as f:
        f.write(full)
    os.replace(out + ".tmp", out)
    return len(full.encode())


if __name__ == "__main__":
    print(write(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:] or None))
