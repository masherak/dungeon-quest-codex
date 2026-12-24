import csv
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from luadata import Parser, tokenize, arr
from paths import CACHE, DB2

RES = sys.argv[1]


def parse_local_table(path):
    text = open(path, encoding="utf-8", errors="replace").read()
    tokens = tokenize(text)
    for i, tok in enumerate(tokens):
        if tok[0] == "name" and tok[1] == "local" and tokens[i + 2][1] == "=" and tokens[i + 3][1] == "{":
            parser = Parser(tokens, {}, None, i + 3)
            return parser.expr()
    raise RuntimeError("no table in " + path)


def lua_str(s):
    return json.dumps(s, ensure_ascii=False)


widgets = parse_local_table(os.path.join(RES, "WidgetAPI.lua"))
global_api = arr(parse_local_table(os.path.join(RES, "GlobalAPI.lua")))
framexml = arr(parse_local_table(os.path.join(RES, "FrameXML.lua")))
events_tbl = parse_local_table(os.path.join(RES, "Events.lua"))
templates = parse_local_table(os.path.join(RES, "Templates.lua"))

events = set()


def walk_events(t):
    if isinstance(t, dict):
        for k, v in t.items():
            if isinstance(v, str):
                events.add(v)
            elif isinstance(v, dict):
                walk_events(v)
            if isinstance(k, str) and k.isupper() and "_" in k:
                events.add(k)


walk_events(events_tbl)

atlases = {}
with open(os.path.join(DB2, "UiTextureAtlasElement.csv"), newline="", encoding="utf-8") as handle:
    elements = {r["ID"]: r["Name"] for r in csv.DictReader(handle)}
with open(os.path.join(DB2, "UiTextureAtlasMember.csv"), newline="", encoding="utf-8") as handle:
    for r in csv.DictReader(handle):
        name = elements.get(r["UiTextureAtlasElementID"])
        if not name:
            continue
        w = int(r["CommittedRight"]) - int(r["CommittedLeft"])
        h = int(r["CommittedBottom"]) - int(r["CommittedTop"])
        key = name.lower()
        is_c60 = "c60" in r["CommittedName"].lower()
        is_2x = r["CommittedName"].lower().endswith("-2x")
        if is_2x:
            w, h = w // 2, h // 2
        prev = atlases.get(key)
        score = (2 if is_c60 else 0) + (0 if is_2x else 1)
        if prev is None or score > prev[2]:
            atlases[key] = (w, h, score)

out = []
out.append("local api = {}")
out.append("api.globals = {")
names = set()
for n in global_api + framexml:
    if isinstance(n, str):
        names.add(n)
for n in sorted(names):
    out.append("[%s]=true," % lua_str(n))
out.append("}")
out.append("api.widgets = {")
for wname, w in sorted(widgets.items()):
    inh = ",".join(lua_str(x) for x in arr(w.get("inherits"))) if isinstance(w, dict) else ""
    meth = ",".join(lua_str(x) for x in arr(w.get("methods"))) if isinstance(w, dict) else ""
    hand = ",".join(lua_str(x) for x in arr(w.get("handlers"))) if isinstance(w, dict) else ""
    if wname == "Region":
        inh = lua_str("ScriptRegion")
    out.append("[%s]={inherits={%s},methods={%s},handlers={%s}}," % (lua_str(wname), inh, meth, hand))
out.append("}")
out.append("api.events = {")
for e in sorted(events):
    out.append("[%s]=true," % lua_str(e))
out.append("}")
out.append("api.templates = {")
for tname, t in sorted(templates.items(), key=lambda kv: str(kv[0])):
    if isinstance(tname, str) and isinstance(t, dict):
        out.append("[%s]=%s," % (lua_str(tname), lua_str(t.get("type") or "")))
out.append("}")
out.append("api.atlases = {")
for name, (w, h, _) in sorted(atlases.items()):
    out.append("[%s]={%d,%d}," % (lua_str(name), w, h))
out.append("}")
out.append("return api")
with open(os.path.join(CACHE, "apidata.lua"), "w", encoding="utf-8") as handle:
    handle.write("\n".join(out) + "\n")
print("globals", len(names), "widgets", len(widgets), "events", len(events), "templates", len(templates), "atlases", len(atlases))
print("widget types:", sorted(widgets.keys())[:80])
