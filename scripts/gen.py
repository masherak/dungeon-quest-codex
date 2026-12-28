import csv
import importlib
import json
import os
import re
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import DB, OUT, classes, group, ids, side as mask_side, spawn_zones, ALLIANCE_MASK, HORDE_MASK
import gen_defs as G
import notes_text
from paths import ADDON, DB2, QUESTIEDB

TARGET = sys.argv[1] if len(sys.argv) > 1 else ADDON

db = DB()
for _qid, _quest in G.MANUAL_QUESTS.items():
    db.quests.setdefault(_qid, _quest)
for _qid, _patch in G.PATCH_QUESTS.items():
    db.quests.setdefault(_qid, {}).update(_patch)
for _nid, _patch in G.PATCH_NPCS.items():
    db.npcs.setdefault(_nid, {}).update(_patch)
for _iid, _patch in G.PATCH_ITEMS.items():
    db.items.setdefault(_iid, {}).update(_patch)
for _oid, _patch in G.PATCH_OBJECTS.items():
    db.objects.setdefault(_oid, {}).update(_patch)
for _qid, _name in G.QUEST_NAMES.items():
    db.quests[_qid]["name"] = _name
for _iid, _name in G.ITEM_NAMES.items():
    db.items[_iid]["name"] = _name
for _quest in db.quests.values():
    if not isinstance(_quest.get("zoneOrSort"), int):
        _quest["zoneOrSort"] = None
meta = json.load(open(os.path.join(OUT, "questie_meta.json"), encoding="utf-8"))
BLACK = {int(k): v for k, v in meta["blacklist"].items()}
PHASE = {int(k): v for k, v in meta["phase"].items()}
TAGS = {int(k): v for k, v in meta["tags"].items()}

WH = {}
_cat = None
for _tok in open(os.path.join(OUT, "wowhead_dungeon_quests.txt"), encoding="utf-8").read().split():
    if _tok.startswith("#"):
        _cat = int(_tok[1:])
        continue
    _p = _tok.split(",")
    WH[int(_p[0])] = {"level": int(_p[1]), "req": int(_p[2]), "side": int(_p[3]), "type": int(_p[4]), "reqclass": int(_p[5]), "status": _p[6], "cat": _cat}


def load_csv(name):
    with open(os.path.join(DB2, name + ".csv"), newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle))


def parse_map_table(path, name):
    text = open(path, encoding="utf-8").read()
    start = text.index(name + " = [[return {") + len(name + " = [[return {")
    end = text.index("}]]", start)
    out = {}
    for m in re.finditer(r"\[(\d+)\]\s*=\s*(\d+)", text[start:end]):
        out[int(m.group(1))] = int(m.group(2))
    return out


ZONES = os.path.join(QUESTIEDB, "support", "Forever", "Zones")
AREA_TO_UIMAP = parse_map_table(os.path.join(ZONES, "areaIdToUiMapId.lua"), "ZoneDB.private.areaIdToUiMapId")
UIMAP_NAMES = {int(r["ID"]): r["Name_lang"] for r in load_csv("UiMap")}
VALID_UIMAPS = {i for i in UIMAP_NAMES if (1411 <= i <= 1458) or i in (2482, 2521, 2548, 2652)}

ALL_DUNGEON_AREAS = {}
for d in G.DUNGEONS:
    for a in d["areas"]:
        ALL_DUNGEON_AREAS[a] = d["key"]
for grp, areas in G.GROUP_AREAS.items():
    for a in areas:
        ALL_DUNGEON_AREAS[a] = grp
EXTRA_INSTANCE_AREAS = {2717: "MC", 2677: "BWL", 1977: "ZG", 3429: "AQ20", 3428: "AQ40", 3456: "NAXX", 3606: "HS", 2159: "ONY"}
for a, k in EXTRA_INSTANCE_AREAS.items():
    ALL_DUNGEON_AREAS.setdefault(a, k)

GROUP_DEFAULT_KEY = {"SM": "SMGY", "DM": "DME", "BRS": "LBRS", "STRAT": "STRATM"}
DM_AREA_KEY = {10022: "DMN", 10023: "DMW", 10024: "DMW", 10025: "DMW", 10026: "DME", 10027: "DME"}
BRS_AREA_KEY = {10007: "UBRS"}


def area_uimap(area):
    ui = AREA_TO_UIMAP.get(area)
    if ui in VALID_UIMAPS:
        return ui
    return None


def location(entity):
    spawns = entity.get("spawns")
    zone_id = entity.get("zoneID")
    candidates = []
    if isinstance(spawns, dict):
        for key, coords in spawns.items():
            try:
                z = int(key)
            except ValueError:
                continue
            if isinstance(coords, list) and coords and isinstance(coords[0], list) and len(coords[0]) >= 2:
                candidates.append((z, coords))
    if not candidates:
        if isinstance(zone_id, int) and zone_id in ALL_DUNGEON_AREAS:
            return {"in": inside_key(zone_id)}
        return None
    candidates.sort(key=lambda c: (0 if c[0] == zone_id else 1, -len(c[1])))
    outdoor = None
    inside = None
    for z, coords in candidates:
        x, y = coords[0][0], coords[0][1]
        if x is None or y is None or x < 0 or y < 0:
            if z in ALL_DUNGEON_AREAS and inside is None:
                inside = {"in": inside_key(z)}
            continue
        ui = area_uimap(z)
        if ui and outdoor is None:
            outdoor = {"m": ui, "x": round(float(x), 1), "y": round(float(y), 1), "n": len(coords)}
    if inside and not outdoor:
        return inside
    if outdoor:
        if inside:
            outdoor["also"] = inside["in"]
        return outdoor
    if isinstance(zone_id, int) and zone_id in ALL_DUNGEON_AREAS:
        return {"in": inside_key(zone_id)}
    return None


def inside_key(area):
    if area in DM_AREA_KEY:
        return DM_AREA_KEY[area]
    if area in BRS_AREA_KEY:
        return BRS_AREA_KEY[area]
    key = ALL_DUNGEON_AREAS.get(area)
    return GROUP_DEFAULT_KEY.get(key, key)


def raw_group_key(area):
    return ALL_DUNGEON_AREAS.get(area)


UNUSED_RX = re.compile(r"<(UNUSED|TXT|NYI|TEST|DNT)|UNUSED|REUSE|\[DNT\]|DEPRECATED|ZZOLD", re.I)


def usable(qid):
    q = db.quests.get(qid)
    if not q or not q.get("name"):
        return False
    if qid in G.EXCLUDE:
        return False
    if BLACK.get(qid) is True:
        return False
    if PHASE.get(qid, 0) >= 3:
        return False
    if UNUSED_RX.search(q["name"]):
        return False
    return True


def npc_friend(npc_id):
    npc = db.npcs.get(npc_id) or {}
    return npc.get("friendlyToFaction")


def quest_side(qid, q=None):
    q = q or db.quests[qid]
    races = q.get("requiredRaces") or 0
    s = mask_side(races)
    if s in ("A", "H"):
        return s
    w = WH.get(qid)
    if w and w["side"] in (1, 2):
        return "A" if w["side"] == 1 else "H"
    friends = set()
    for npc_id in ids(group(q.get("startedBy"), 1)):
        f = npc_friend(npc_id)
        if f:
            friends.add(f)
    if not friends:
        for npc_id in ids(group(q.get("finishedBy"), 1)):
            f = npc_friend(npc_id)
            if f:
                friends.add(f)
    if friends == {"A"}:
        return "A"
    if friends == {"H"}:
        return "H"
    return None


RACE_BITS = {1: 1, 2: 2, 3: 4, 4: 8, 5: 16, 6: 32, 7: 64, 8: 128, 95: 4294967296, 96: 8589934592}


def quest_races(q):
    races = q.get("requiredRaces") or 0
    if not races:
        return None
    if races in (ALLIANCE_MASK, HORDE_MASK, ALLIANCE_MASK + HORDE_MASK, 77, 178, 255):
        return None
    out = [rid for rid, bit in RACE_BITS.items() if races & bit]
    a = [r for r in out if r in (1, 3, 4, 7, 95)]
    h = [r for r in out if r in (2, 5, 6, 8, 96)]
    if len(a) in (4, 5) and not h:
        return None
    if len(h) in (4, 5) and not a:
        return None
    return sorted(out) or None


def quest_tag(qid):
    w = WH.get(qid)
    t = None
    if w and w["type"]:
        t = w["type"]
    elif qid in TAGS:
        t = TAGS[qid][0]
    return {81: 1, 62: 2, 1: 3}.get(t)


def quest_flags(qid, q, lead_in=False):
    flags = 0
    special = q.get("specialFlags") or 0
    qflags = q.get("questFlags") or 0
    if special & 1:
        flags |= 1
    if qflags & 32768 or (q.get("name") or "").startswith("In Demand"):
        flags |= 2
    if qflags & 4096:
        flags |= 4
    w = WH.get(qid)
    status = w["status"] if w else ""
    if (w and status.startswith("n")) or qid >= 90000:
        flags |= 8
    if "G" in status[1:]:
        flags |= 16
    if "O" in status[1:]:
        flags |= 32
    if "l" in status[1:] or "q" in status[1:]:
        flags |= 64
    if q.get("breadcrumbForQuestId"):
        flags |= 128
    if "N" in status[1:]:
        flags |= 256
    return flags


def id_list(value):
    out = []
    for v in value or []:
        if isinstance(v, int) and v > 0:
            out.append(v)
    return out


def givers(value):
    out = []
    for npc_id in ids(group(value, 1)):
        out.append((1, npc_id))
    for object_id in ids(group(value, 2)):
        out.append((2, object_id))
    for item_id in ids(group(value, 3)):
        out.append((3, item_id))
    return out


def first_value(entry):
    if isinstance(entry, list):
        return entry[0] if entry else None
    if isinstance(entry, dict):
        return entry.get("1")
    return entry


def objectives(q):
    out = []
    ob = q.get("objectives")
    for kind in (1, 2, 3):
        for entry in group(ob, kind):
            entity_id = first_value(entry)
            if isinstance(entity_id, int):
                out.append((kind, entity_id))
    for entry in group(ob, 5):
        credited = first_value(entry)
        if isinstance(credited, list):
            for npc_id in credited[:4]:
                if isinstance(npc_id, int):
                    out.append((1, npc_id))
    return out


def entity_wing_areas(kind, entity_id, depth=0):
    areas = set()
    if kind == 1:
        e = db.npcs.get(entity_id)
        if e:
            areas |= spawn_zones(e)
    elif kind == 2:
        e = db.objects.get(entity_id)
        if e:
            areas |= spawn_zones(e)
    elif kind == 3 and depth < 1:
        item = db.items.get(entity_id) or {}
        for npc_id in (item.get("npcDrops") or []):
            areas |= entity_wing_areas(1, npc_id, depth + 1)
        for object_id in (item.get("objectDrops") or []):
            areas |= entity_wing_areas(2, object_id, depth + 1)
    return areas


def auto_dm_wings(qid):
    q = db.quests[qid]
    areas = set()
    for kind, eid in givers(q.get("startedBy")) + givers(q.get("finishedBy")) + objectives(q):
        areas |= entity_wing_areas(kind, eid)
    return sorted({G.DM_AREA_WING[a] for a in areas if a in G.DM_AREA_WING})


selection = {}
warnings = []
by_key = {d["key"]: d for d in G.DUNGEONS}

for d in G.DUNGEONS:
    if d.get("group"):
        continue
    areas = set(d.get("sortareas") or d["areas"])
    pool = set()
    for qid, q in db.quests.items():
        if q.get("zoneOrSort") in areas:
            pool.add(qid)
    for qid, w in WH.items():
        if w["cat"] in areas and qid in db.quests:
            pool.add(qid)
    for qid in G.EXTRA.get(d["key"], []):
        if qid in db.quests:
            pool.add(qid)
        else:
            warnings.append("EXTRA quest %d for %s missing in DB" % (qid, d["key"]))
    selection[d["key"]] = sorted(q for q in pool if usable(q))

for grp, areas in G.GROUP_AREAS.items():
    areas = set(areas)
    pool = set()
    for qid, q in db.quests.items():
        if q.get("zoneOrSort") in areas:
            pool.add(qid)
    for qid, w in WH.items():
        if w["cat"] in areas and qid in db.quests:
            pool.add(qid)
    for qid in G.GROUP_EXTRA.get(grp, []):
        if qid in db.quests:
            pool.add(qid)
        else:
            warnings.append("GROUP_EXTRA quest %d for %s missing in DB" % (qid, grp))
    wing_entries = [d for d in G.DUNGEONS if d.get("group") == grp]
    for d in wing_entries:
        selection[d["key"]] = []
    for qid in sorted(pool):
        if not usable(qid):
            continue
        wings = G.WINGS.get(qid)
        if not wings and grp == "DM":
            wings = auto_dm_wings(qid)
        if not wings:
            warnings.append("no wing for quest %d %s in %s -> all wings" % (qid, db.quests[qid].get("name"), grp))
            wings = [d["wing"] for d in wing_entries]
        for d in wing_entries:
            if d["wing"] in wings:
                selection[d["key"]].append(qid)

selected = set()
for key, qs in selection.items():
    selected |= set(qs)


def relations(qid, faction=None):
    q = db.quest(qid, faction)
    parent = q.get("parentQuest") or q.get("availableStartingWith")
    return {
        "p": id_list(q.get("preQuestSingle")),
        "pa": id_list(q.get("preQuestGroup")),
        "nx": q.get("nextQuestInChain") if isinstance(q.get("nextQuestInChain"), int) and q.get("nextQuestInChain") > 0 else None,
        "bc": id_list(q.get("breadcrumbs")),
        "bf": q.get("breadcrumbForQuestId") if isinstance(q.get("breadcrumbForQuestId"), int) else None,
        "pq": parent if isinstance(parent, int) and parent > 0 else None,
        "ex": id_list(q.get("exclusiveTo")),
    }


closure = set(selected)
frontier = list(selected)
depth = {q: 0 for q in selected}
while frontier:
    qid = frontier.pop()
    if depth[qid] >= 14:
        continue
    for faction in (None, "Alliance", "Horde"):
        rel = relations(qid, faction)
        linked = rel["p"] + rel["pa"] + rel["bc"] + ([rel["pq"]] if rel["pq"] else [])
        if depth[qid] <= 1 and rel["nx"]:
            linked.append(rel["nx"])
        for other in linked:
            if other in db.quests and other not in closure and db.quests[other].get("name") and BLACK.get(other) is not True:
                closure.add(other)
                depth[other] = depth[qid] + 1
                frontier.append(other)

children = defaultdict(set)
for qid in list(db.quests.keys()):
    if qid not in closure:
        q = db.quests[qid]
        pre = id_list(q.get("preQuestSingle")) + id_list(q.get("preQuestGroup"))
        if any(p in selected for p in pre) and usable(qid) and q.get("name"):
            for p in pre:
                if p in selected:
                    children[p].add(qid)
follow = set()
for p, kids in children.items():
    if len(kids) <= 3:
        follow |= kids
closure |= follow
closure |= {qid for qid in G.CHAIN_EXTRA if usable(qid)}

print("selected quests:", len(selected), "closure:", len(closure))

npc_used = set()
obj_used = set()
item_used = set()
faction_used = set()


def use_entity(kind, eid):
    if kind == 1:
        npc_used.add(eid)
    elif kind == 2:
        obj_used.add(eid)
    elif kind == 3:
        item_used.add(eid)


def lua_str(value):
    return json.dumps(value, ensure_ascii=False)


def lua_list(values):
    return "{" + ",".join(str(v) for v in values) + "}"


def lua_pairs(values):
    return "{" + ",".join("{%d,%d}" % (k, v) for k, v in values) + "}"


def quest_record(qid, full):
    q = db.quests[qid]
    parts = []
    parts.append("n=%s" % lua_str(q.get("name")))
    level = q.get("questLevel")
    req = q.get("requiredLevel")
    w = WH.get(qid)
    if w:
        if isinstance(req, int) and w["req"] and w["req"] < req:
            req = w["req"]
        if not isinstance(level, int):
            level = w["level"]
    if isinstance(level, int):
        parts.append("l=%d" % level)
    if isinstance(req, int) and req > 0:
        parts.append("r=%d" % req)
    s = quest_side(qid)
    if s:
        parts.append("s=%d" % (1 if s == "A" else 2))
    if qid in G.NEEDS_ITEM:
        parts.append("hi=%d" % G.NEEDS_ITEM[qid])
        use_entity(3, G.NEEDS_ITEM[qid])
    standing = q.get("requiredMinRep")
    if isinstance(standing, list) and len(standing) == 2:
        parts.append("rp=%s" % lua_list(standing))
        faction_used.add(standing[0])
    cmask = q.get("requiredClasses") or 0
    if cmask and cmask != 1503:
        parts.append("c=%d" % cmask)
    races = quest_races(q)
    if races:
        parts.append("rc=%s" % lua_list(races))
    tag = quest_tag(qid)
    if tag:
        parts.append("g=%d" % tag)
    flags = quest_flags(qid, q)
    if flags:
        parts.append("f=%d" % flags)
    st = givers(q.get("startedBy"))
    en = givers(q.get("finishedBy"))
    for kind, eid in st + en:
        use_entity(kind, eid)
    if st:
        parts.append("st=%s" % lua_pairs(st))
    if en:
        parts.append("en=%s" % lua_pairs(en))
    rel = relations(qid)
    if rel["p"]:
        parts.append("p=%s" % lua_list(rel["p"]))
    if rel["pa"]:
        parts.append("pa=%s" % lua_list(rel["pa"]))
    if rel["nx"]:
        parts.append("nx=%d" % rel["nx"])
    if rel["bc"]:
        parts.append("bc=%s" % lua_list(rel["bc"]))
    if rel["bf"]:
        parts.append("bf=%d" % rel["bf"])
    if rel["pq"]:
        parts.append("pq=%d" % rel["pq"])
    if rel["ex"]:
        parts.append("ex=%s" % lua_list(rel["ex"]))
    text = q.get("objectivesText")
    if isinstance(text, list):
        joined = " ".join(t.strip() for t in text if isinstance(t, str) and t.strip())
        joined = re.sub(r"\s+", " ", joined).strip()
        if joined:
            parts.append("t=%s" % lua_str(joined))
    if full:
        ob = objectives(q)
        seen = set()
        ob2 = []
        for kind, eid in ob:
            if (kind, eid) not in seen:
                seen.add((kind, eid))
                ob2.append((kind, eid))
                use_entity(kind, eid)
        if ob2:
            parts.append("o=%s" % lua_pairs(ob2[:10]))
        elif any(group(q.get("objectives"), kind) for kind in (1, 2, 3, 5)):
            warnings.append("objectives of quest %d %s have an unknown form" % (qid, q.get("name")))
        trig = q.get("triggerEnd")
        if isinstance(trig, list) and trig and isinstance(trig[0], str) and trig[0].strip():
            parts.append("tr=%s" % lua_str(trig[0].strip()))
        src = q.get("sourceItemId")
        if isinstance(src, int) and src > 0:
            parts.append("si=%d" % src)
            use_entity(3, src)
        needs = [i for i in id_list(q.get("requiredSourceItems")) if i != src]
        if needs:
            parts.append("ni=%s" % lua_list(needs[:6]))
            for i in needs[:6]:
                use_entity(3, i)
        skill = q.get("requiredSkill")
        if isinstance(skill, list) and len(skill) == 2 and skill[0]:
            parts.append("sk=%s" % lua_list(skill))
    fa_parts = []
    for faction, letter in (("Alliance", "A"), ("Horde", "H")):
        dyn = db.quests_dyn.get(faction, {}).get(qid)
        if not dyn:
            continue
        sub = []
        if "startedBy" in dyn:
            g2 = givers(dyn["startedBy"])
            for kind, eid in g2:
                use_entity(kind, eid)
            if g2 != st:
                sub.append("st=%s" % lua_pairs(g2))
        if "finishedBy" in dyn:
            g2 = givers(dyn["finishedBy"])
            for kind, eid in g2:
                use_entity(kind, eid)
            if g2 != en:
                sub.append("en=%s" % lua_pairs(g2))
        if "nextQuestInChain" in dyn:
            v = dyn["nextQuestInChain"]
            if isinstance(v, int) and v != (rel["nx"] or 0):
                sub.append("nx=%d" % v)
        if "preQuestSingle" in dyn:
            v = id_list(dyn["preQuestSingle"])
            if v != rel["p"]:
                sub.append("p=%s" % lua_list(v))
        if "preQuestGroup" in dyn:
            v = id_list(dyn["preQuestGroup"])
            if v != rel["pa"]:
                sub.append("pa=%s" % lua_list(v))
        if sub:
            fa_parts.append("%s={%s}" % (letter, ",".join(sub)))
    if fa_parts:
        parts.append("fa={%s}" % ",".join(fa_parts))
    return "[%d]={%s}," % (qid, ",".join(parts))


quest_lines = []
for qid in sorted(closure):
    quest_lines.append(quest_record(qid, qid in selected))

for qid in closure:
    for faction in ("Alliance", "Horde"):
        dyn = db.quests_dyn.get(faction, {}).get(qid) or {}
        for field in ("startedBy", "finishedBy"):
            if field in dyn:
                for kind, eid in givers(dyn[field]):
                    use_entity(kind, eid)

item_lines = []
pending_items = sorted(item_used)
for item_id in pending_items:
    item = db.items.get(item_id) or {}
    name = item.get("name") or ("Item %d" % item_id)
    sources = []
    npcs = [n for n in (item.get("npcDrops") or []) if isinstance(n, int)]
    objs = [o for o in (item.get("objectDrops") or []) if isinstance(o, int)]

    def npc_rank(n):
        e = db.npcs.get(n) or {}
        return (-(e.get("rank") or 0), n)
    npcs_sorted = sorted(npcs, key=npc_rank)
    for n in npcs_sorted[:4]:
        sources.append((1, n))
        npc_used.add(n)
    for o in objs[:2]:
        sources.append((2, o))
        obj_used.add(o)
    more = max(0, len(npcs) - 4) + max(0, len(objs) - 2)
    vendor = 1 if item.get("vendors") else 0
    extra = ""
    if sources:
        extra += "," + lua_pairs(sources)
    elif more or vendor:
        extra += ",nil"
    if more or vendor:
        extra += ",%d" % more
    if vendor:
        extra += ",1"
    item_lines.append("[%d]={%s%s}," % (item_id, lua_str(name), extra))


CREDIT_RX = re.compile(r"^\[DNT\] Kill Credit: ")


def entity_line(eid, e):
    name = CREDIT_RX.sub("", e.get("name") or "?")
    loc = location(e)
    if not loc:
        return "[%d]={%s}," % (eid, lua_str(name))
    if "in" in loc:
        return "[%d]={%s,%s}," % (eid, lua_str(name), lua_str(loc["in"]))
    extra = ""
    if loc.get("also"):
        extra = ",%s" % lua_str(loc["also"])
    return "[%d]={%s,%d,%s,%s%s}," % (eid, lua_str(name), loc["m"], ("%.1f" % loc["x"]), ("%.1f" % loc["y"]), extra)


npc_lines = []
for npc_id in sorted(npc_used):
    e = db.npcs.get(npc_id)
    if e:
        npc_lines.append(entity_line(npc_id, e))
obj_lines = []
for object_id in sorted(obj_used):
    e = db.objects.get(object_id)
    if e:
        obj_lines.append(entity_line(object_id, e))

encounters = defaultdict(list)
for r in load_csv("DungeonEncounter"):
    if r["DifficultyID"] in ("0", "1"):
        encounters[int(r["MapID"])].append((int(r["OrderIndex"] or 0), int(r["ID"]), r["Name_lang"]))
BOSS_FIX = {"Geilhast": "Gelihast", "Ras Frostwhisperer": "Ras Frostwhisper", "Kirtonos": "Kirtonos the Herald"}


def bosses_for(d):
    grp = d.get("group")
    if grp:
        return G.BOSS_WINGS[grp][d["wing"]]
    override = G.BOSS_ORDER_OVERRIDE.get(d["map"])
    if override:
        return override
    rows = sorted(encounters.get(d["map"], []))
    names = []
    for _, _, name in rows:
        name = BOSS_FIX.get(name, name)
        if name not in names:
            names.append(name)
    return names


def order_quests(qs):
    qs = list(qs)
    qset = set(qs)
    parent = {q: q for q in qs}

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    def union(a, b):
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[rb] = ra
    edges = defaultdict(set)
    for q in qs:
        for faction in (None, "Alliance", "Horde"):
            rel = relations(q, faction)
            for p in rel["p"] + rel["pa"] + rel["bc"]:
                if p in qset and p != q:
                    union(p, q)
                    edges[p].add(q)
            if rel["nx"] in qset and rel["nx"] != q:
                union(q, rel["nx"])
                edges[q].add(rel["nx"])
    comps = defaultdict(list)
    for q in qs:
        comps[find(q)].append(q)

    def lvl(q):
        v = db.quests[q]
        return (v.get("questLevel") or 0, v.get("requiredLevel") or 0, q)
    ordered = []
    for root, members in sorted(comps.items(), key=lambda kv: min(lvl(m) for m in kv[1])):
        indeg = {m: 0 for m in members}
        for a in members:
            for b in edges.get(a, ()):
                if b in indeg:
                    indeg[b] += 1
        ready = sorted([m for m in members if indeg[m] == 0], key=lvl)
        done = []
        while ready:
            cur = ready.pop(0)
            done.append(cur)
            for b in sorted(edges.get(cur, ()), key=lvl):
                if b in indeg:
                    indeg[b] -= 1
                    if indeg[b] == 0:
                        ready.append(b)
            ready.sort(key=lvl)
        for m in sorted(members, key=lvl):
            if m not in done:
                done.append(m)
        ordered.extend(done)
    return ordered


dungeon_lines = []
for d in G.DUNGEONS:
    qs = order_quests(selection.get(d["key"], []))
    art = G.NEW_ART.get(d["map"]) or G.CLASSIC_ART.get(d["map"])
    art_kind = 2 if d["map"] in G.NEW_ART else 1
    ent = []
    for area, x, y in d["ent"]:
        ui = area_uimap(area)
        if ui:
            ent.append("{%d,%s,%s}" % (ui, x, y))
        else:
            warnings.append("no uimap for entrance area %s of %s" % (area, d["key"]))
    fields = [
        "key=%s" % lua_str(d["key"]),
        "name=%s" % lua_str(d["name"]),
        "map=%d" % d["map"],
        "act=%d" % d["act"],
        "min=%d" % d["min"],
        "max=%d" % d["max"],
        "ent={%s}" % ",".join(ent),
    ]
    if d.get("short"):
        fields.append("short=%s" % lua_str(d["short"]))
    if art:
        fields.append("art=%d" % art)
        fields.append("artKind=%d" % art_kind)
    if d.get("group"):
        fields.append("group=%s" % lua_str(d["group"]))
    if d.get("new"):
        fields.append("new=true")
    if d.get("raid"):
        fields.append("raid=true")
    if d.get("players"):
        fields.append("players=%d" % d["players"])
    if d.get("side"):
        fields.append("side=%d" % (1 if d["side"] == "A" else 2))
    fields.append("bosses={%s}" % ",".join(lua_str(b) for b in bosses_for(d)))
    fields.append("quests=%s" % lua_list(qs))
    dungeon_lines.append("{%s}," % ",".join(fields))

os.makedirs(os.path.join(TARGET, "Data"), exist_ok=True)
HEADER = "local _, ns = ...\nns.Data = ns.Data or {}\n"

with open(os.path.join(TARGET, "Data", "Dungeons.lua"), "w", encoding="utf-8") as handle:
    handle.write(HEADER)
    handle.write("ns.Data.Build = %s\n" % lua_str(G.BUILD))
    handle.write("ns.Data.Dungeons = {\n" + "\n".join(dungeon_lines) + "\n}\n")
    handle.write("ns.Data.MapNames = {\n" + "\n".join("[%d]=%s," % (i, lua_str(UIMAP_NAMES[i])) for i in sorted(VALID_UIMAPS)) + "\n}\n")

with open(os.path.join(TARGET, "Data", "Quests.lua"), "w", encoding="utf-8") as handle:
    handle.write(HEADER)
    handle.write("ns.Data.Quests = {\n" + "\n".join(quest_lines) + "\n}\n")

with open(os.path.join(TARGET, "Data", "Entities.lua"), "w", encoding="utf-8") as handle:
    handle.write(HEADER)
    handle.write("ns.Data.NPC = {\n" + "\n".join(npc_lines) + "\n}\n")
    handle.write("ns.Data.Obj = {\n" + "\n".join(obj_lines) + "\n}\n")
    handle.write("ns.Data.Item = {\n" + "\n".join(item_lines) + "\n}\n")
    handle.write("ns.Data.Faction = {\n" + "\n".join("[%d]=%s," % (i, lua_str(G.FACTIONS[i])) for i in sorted(faction_used)) + "\n}\n")

note_quests = {}
note_dungeons = {}
for module_name in ("notes_classic_a", "notes_classic_b", "notes_new", "notes_raid"):
    if not os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), module_name + ".py")):
        continue
    module = importlib.import_module(module_name)
    for qid, text in module.QUESTS.items():
        if qid in note_quests:
            warnings.append("duplicate quest note %s in %s" % (qid, module_name))
        note_quests[qid] = text
    for key, text in module.DUNGEONS.items():
        if key in note_dungeons:
            warnings.append("duplicate dungeon note %s in %s" % (key, module_name))
        note_dungeons[key] = text
dungeon_keys = [d["key"] for d in G.DUNGEONS]
for qid in sorted(note_quests):
    if qid not in closure:
        warnings.append("note for quest %s which is not in the data" % qid)
for key in note_dungeons:
    if key not in dungeon_keys:
        warnings.append("note for unknown dungeon %s" % key)


def write_notes(code, dungeons, quests):
    with open(os.path.join(TARGET, "Data", "Notes_%s.lua" % code), "w", encoding="utf-8") as handle:
        handle.write("local _, ns = ...\n\nns:RegisterNotes(\"%s\", {\n" % code)
        handle.write("dungeons = {\n")
        for key in dungeon_keys:
            if key in dungeons:
                handle.write("%s=%s,\n" % (key, lua_str(dungeons[key])))
        handle.write("},\nquests = {\n")
        for qid in sorted(quests):
            if qid in closure:
                handle.write("[%d]=%s,\n" % (qid, lua_str(quests[qid])))
        handle.write("},\n})\n")


write_notes("enUS", note_dungeons, note_quests)
for code in notes_text.languages():
    dungeons, quests, problems = notes_text.load(code)
    warnings.extend(problems)
    warnings.extend(notes_text.compare(code, note_dungeons, note_quests, dungeons, quests))
    write_notes(code, dungeons, quests)

summary = {"selection": selection, "selected": sorted(selected), "closure": sorted(closure)}
with open(os.path.join(OUT, "gen_summary.json"), "w", encoding="utf-8") as handle:
    json.dump(summary, handle)

print("dungeons:", len(G.DUNGEONS))
for d in G.DUNGEONS:
    print("  %-7s %-34s %3d quests  bosses=%d" % (d["key"], d["name"], len(selection.get(d["key"], [])), len(bosses_for(d))))
print("npcs:", len(npc_lines), "objects:", len(obj_lines), "items:", len(item_lines), "quests:", len(quest_lines))
for name in ("Dungeons.lua", "Quests.lua", "Entities.lua"):
    print("  %s %d bytes" % (name, os.path.getsize(os.path.join(TARGET, "Data", name))))
if warnings:
    print("WARNINGS:")
    for w in warnings:
        print("  -", w)
