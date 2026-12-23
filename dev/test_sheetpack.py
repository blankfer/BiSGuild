"""dev/sheetpack.py on an invented raid: what goes in comes back out.  python dev/test_sheetpack.py"""
import base64
import json
import os
import re
import sys
import tempfile
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sheetpack as P

PLAIN, RED = {"bg": "#ffffff"}, {"bg": "#F8AAAA", "fc": "#112233", "sz": 9, "ha": "center", "va": "middle", "w": 1, "bd": {"r": ["thin", "#000000"]}}
SH = {"name": 'gear "issues"', "frozen": [1, 1], "cols": [100, 50], "rows": [21, 21, 21, 21], "merges": [[1, 1, 1, 2], [2, 1, 4, 1]], "styles": [PLAIN, RED],
      "draw": [{"col": 2, "dx": 5, "row": 2, "dy": 3, "sh": [[0, 0, 40.4, 20, "#b9a3ee", "a|b", 10]]}],
      "cells": [[["Title", 0], ["", 1]], [["\u2716 Hat", 1, {"n": "No enchant\nItem 5: Hat"}], ["62%*", 0, {"r": [["62%", {}], ["*", {"fc": "#9a86d6"}]]}]],
                [["", 0], ["1", 0, {"c": 1}]], [["", 0], ["", 0]]]}
with tempfile.TemporaryDirectory() as d:
    def put(key, zone):
        for k in ("cla", "rpb"):
            json.dump({"zone": zone, "made": 5000, "sheets": [SH]}, open(os.path.join(d, f"{key}-{k}.json"), "w"))
    put("AAA", "")
    put("AAA_hyjal-summit", "Hyjal Summit")
    put("BBB", "")
    put("ZZZ", "Somebody Else's Raid")                                        # another guild's, named by no night
    json.dump({}, open(os.path.join(d, "CCC-cla.json"), "w"))                 # half a pair: left out
    url = "https://example.test/reports/"
    nights = [{"report": url + "BBB", "raid": "The Hole", "sheet": ["BBB", 5, 0]}, {"report": url + "NEW", "raid": "The Hole"},
              {"report": url + "AAA/", "raid": "Hyjal Summit", "sheet": ["AAA_hyjal-summit", 5, 1]}, {"report": url + "CCC", "raid": "x", "sheet": ["CCC", 5, 0]},
              {"report": url + "BBB", "raid": "Tree Hill", "sheet": ["BBB", 5, 0]}, {"report": url + "DDD", "raid": "x", "sheet": ["../ZZZ", 5, 0]}]
    out = os.path.join(d, "out", "Sheets.lua")
    assert P.write(d, out, 'The "Guild"', nights) > 500
    assert P.write(d, out, 'The "Guild"', nights) == "same"
    s = open(out, encoding="utf-8").read()
    assert re.findall(r'code = "(\w+)", zone = "([^"]*)", made = (\d+)', s) == [("BBB", "", "5"), ("AAA", "Hyjal Summit", "5")], "what the nights name, each once, newest first, and nothing else in the folder"
    assert 'guild = "The \\"Guild\\""' in s and 'n = "gear \\"issues\\""' in s
    o = json.loads(zlib.decompress(base64.b64decode(re.search(r'z = "([^"]+)"', s)[1])))
    assert len(o["t"]) == 3 and len(o["r"]) == 3, "the blank row at the end is cut"
    assert o["m"] == [[1, 1, 1, 2], [2, 1, 3, 1]], "and merges end where the rows end"
    assert o["s"][1] == {"b": "f8aaaa", "c": "112233", "z": 12.0, "h": "c", "v": "m", "w": 1, "e": "000000"}
    assert o["t"][0] == [[1, "Title"], 2]
    assert o["t"][1][0][2] == "No enchant\nItem 5: Hat" and "RaidTargetingIcon_7" in o["t"][1][0][1]
    assert o["t"][1][1] == [1, "62%|cff9a86d6*|r"] and o["t"][2][1] == [1, "[x]"]
    assert o["d"] == [[105, 24, 40, 20, "b9a3ee", "a||b", 13.3]]
    assert P.write(d, out, "x", []) == "none" and P.write(d, out, "x", [{"report": url + "ZZZ"}]) == "none"
print("sheetpack: all good")
