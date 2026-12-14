"""Wowhead's WoW: Forever BiS gear guides -> Data/WowheadBiS.lua (Arn, 13 Dec 2026: "Feed the Shift box").

    python dev/wowhead_bis.py            # fetch all 27 class/spec guides, write Data/WowheadBiS.lua
    python dev/wowhead_bis.py --check    # fetch and print what changed, write nothing

The guides' own markup is in the page source: tables of [tr][td]<rank>[/td][td][item=ID]...[/tr]. The rank cell is
"BiS", "Great", "Good", "Option"... with the guide author's own words beside it; a "Raid BiS" gear-set table has the
SLOT in that cell instead (every row of it is BiS). One item can sit in several rows of a guide - its best rank wins.

Ranks in the file: 1 BiS, 2 great, 3 good, 4 an option. Re-run it when the guides change (their "updated" dates are
in the file) - nothing in the game fetches anything.
"""
import json
import re
import sys
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "Data" / "WowheadBiS.lua"
BASE = "https://www.wowhead.com/forever/guide/classes/{}/{}/bis-gear"

# class (the game's file name, as RCLC's candidate.class) -> spec -> role (RCLC's candidate.role words)
SPECS = {
    "DRUID": {"balance": "DAMAGER", "feral": "TANK DAMAGER", "restoration": "HEALER"},
    "HUNTER": {"beast-mastery": "DAMAGER", "marksmanship": "DAMAGER", "survival": "DAMAGER"},
    "MAGE": {"arcane": "DAMAGER", "fire": "DAMAGER", "frost": "DAMAGER"},
    "PALADIN": {"holy": "HEALER", "protection": "TANK", "retribution": "DAMAGER"},
    "PRIEST": {"discipline": "HEALER", "holy": "HEALER", "shadow": "DAMAGER"},
    "ROGUE": {"assassination": "DAMAGER", "combat": "DAMAGER", "subtlety": "DAMAGER"},
    "SHAMAN": {"elemental": "DAMAGER", "enhancement": "DAMAGER", "restoration": "HEALER"},
    "WARLOCK": {"affliction": "DAMAGER", "demonology": "DAMAGER", "destruction": "DAMAGER"},
    "WARRIOR": {"arms": "DAMAGER", "fury": "DAMAGER", "protection": "TANK"},
}

SLOTS = {"head", "neck", "shoulders", "shoulder", "back", "cloak", "chest", "wrist", "wrists", "hands", "gloves",
         "waist", "belt", "legs", "feet", "boots", "finger", "finger 1", "finger 2", "ring", "ring 1", "ring 2",
         "trinket", "trinket 1", "trinket 2", "main hand", "off hand", "weapon", "ranged", "wand", "idol", "relic",
         "totem", "libram", "two hand", "one hand"}


def rank_of(cell):
    """1..4 from the rank cell's words, or None (not a rank: a note, a set line, a column that slipped)."""
    w = re.sub(r"\[[^\]]*\]", "", cell).strip().lower()
    first = w.split("\n")[0].strip()
    if first in SLOTS:
        return 1
    if re.search(r"\bpre-bis\b", first) and "/" not in first:
        return 3
    if re.search(r"\bnear bis\b", first):
        return 2
    if re.search(r"\bbis\b", first):
        return 1
    if first.startswith("great"):
        return 2
    if first.startswith("good") or first.startswith("decent"):
        return 3
    if re.match(r"(option|optional|okay|situational|replace)", first):
        return 4
    return None


def parse(src):
    s = src.replace("\\r\\n", "\n").replace("\\n", "\n").replace("\\/", "/")
    items = {}
    for row in s.split("[tr")[1:]:
        cells = [re.sub(r"^[^\]]*\]", "", c).split("[/td]")[0] for c in row.split("[td")[1:]]
        if len(cells) < 2:
            continue
        r = rank_of(cells[0])
        m = re.search(r"\[item=(\d+)", cells[1])
        if r is None or not m:
            continue
        i = int(m.group(1))
        items[i] = min(items.get(i, 9), r)
    upd = re.search(r'"dateModified"\s*:\s*"(\d{4}-\d\d-\d\d)', src) or re.search(r"(\d{4}-\d\d-\d\d)T\d\d:\d\d", src)
    return items, upd.group(1) if upd else "?"


def fetch(cls, spec):
    req = urllib.request.Request(BASE.format(cls.lower(), spec), headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read().decode("utf-8", "replace")


def lua(data):
    out = ["-- BiSGuild :: Data/WowheadBiS.lua - WRITTEN BY dev/wowhead_bis.py, do not edit by hand.",
           "-- Wowhead's WoW: Forever BiS gear guides, one per class and spec: item id -> 1 BiS, 2 great, 3 good,",
           "-- 4 an option. Read by the loot council's Shift box (Core/Council.lua) beside our own numbers.",
           "local _, ns = ...",
           "ns.WowheadBiS = {"]
    for cls in sorted(data):
        out.append(f'    {cls} = {{')
        for spec in sorted(data[cls]):
            d = data[cls][spec]
            ids = ", ".join(f"[{i}]={r}" for i, r in sorted(d["items"].items()))
            out.append(f'        ["{spec}"] = {{ role = "{d["role"]}", updated = "{d["updated"]}", items = {{ {ids} }} }},')
        out.append("    },")
    out.append("}")
    return "\n".join(out) + "\n"


def main():
    data, n = {}, 0
    for cls, specs in SPECS.items():
        for spec, role in specs.items():
            items, upd = parse(fetch(cls, spec))
            if len(items) < 5:
                sys.exit(f"{cls} {spec}: only {len(items)} items read - the page changed shape, nothing written")
            data.setdefault(cls, {})[spec] = {"role": role, "updated": upd, "items": items}
            n += len(items)
            print(f"{cls:8} {spec:14} {len(items):4} items  updated {upd}")
    text = lua(data)
    if "--check" in sys.argv:
        old = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
        print("same as Data/WowheadBiS.lua" if old == text else "Data/WowheadBiS.lua would change")
        return
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"wrote {OUT.name}: {n} rows over {sum(len(v) for v in data.values())} guides")


if __name__ == "__main__":
    main()
