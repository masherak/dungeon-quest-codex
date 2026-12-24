import json
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from luadata import KeyEnum, Unresolved, Parser, arr, tokenize

ROOT = sys.argv[1]
OUT = sys.argv[2]
CORR = os.path.join(ROOT, "src", "corrections")
FOREVER = os.path.join(CORR, "Forever")

QUEST_FIELDS = ['name', 'startedBy', 'finishedBy', 'requiredLevel', 'questLevel', 'requiredRaces', 'requiredClasses', 'objectivesText', 'triggerEnd', 'objectives', 'sourceItemId', 'preQuestGroup', 'preQuestSingle', 'childQuests', 'inGroupWith', 'exclusiveTo', 'zoneOrSort', 'requiredSkill', 'requiredMinRep', 'requiredMaxRep', 'requiredSourceItems', 'nextQuestInChain', 'questFlags', 'specialFlags', 'parentQuest', 'reputationReward', 'breadcrumbForQuestId', 'breadcrumbs', 'extraObjectives', 'requiredSpell', 'requiredSpecialization', 'requiredMaxLevel', 'availableUntilCompleted', 'availableStartingWith', 'requiredRanks', 'disabledByQuest']
QUEST_SHAPES = {'startedBy': 'questgivers', 'finishedBy': 'questgivers', 'objectivesText': 'stringarray', 'triggerEnd': 'trigger', 'objectives': 'objectives', 'preQuestGroup': 'idarray', 'preQuestSingle': 'idarray', 'childQuests': 'idarray', 'inGroupWith': 'idarray', 'exclusiveTo': 'idarray', 'requiredSkill': 'pair', 'requiredMinRep': 'pair', 'requiredMaxRep': 'pair', 'requiredSourceItems': 'idarray', 'reputationReward': 'reputationpairs', 'breadcrumbs': 'idarray', 'extraObjectives': 'extraobjectives', 'requiredRanks': 'pairs'}
NPC_FIELDS = ['name', 'minLevelHealth', 'maxLevelHealth', 'minLevel', 'maxLevel', 'rank', 'spawns', 'waypoints', 'zoneID', 'questStarts', 'questEnds', 'factionID', 'friendlyToFaction', 'subName', 'npcFlags']
NPC_SHAPES = {'spawns': 'spawnlist', 'waypoints': 'waypointlist', 'questStarts': 'idarray', 'questEnds': 'idarray'}
OBJECT_FIELDS = ['name', 'questStarts', 'questEnds', 'spawns', 'zoneID', 'factionID', 'waypoints']
OBJECT_SHAPES = {'questStarts': 'idarray', 'questEnds': 'idarray', 'spawns': 'spawnlist', 'waypoints': 'waypointlist'}
ITEM_FIELDS = ['name', 'npcDrops', 'objectDrops', 'itemDrops', 'startQuest', 'questRewards', 'flags', 'foodType', 'itemLevel', 'requiredLevel', 'ammoType', 'class', 'subClass', 'vendors', 'relatedQuests', 'teachesSpell']
ITEM_SHAPES = {'npcDrops': 'idarray', 'objectDrops': 'idarray', 'itemDrops': 'idarray', 'questRewards': 'idarray', 'vendors': 'idarray', 'relatedQuests': 'idarray'}

GROUPED = {'questgivers', 'objectives', 'spawnlist', 'waypointlist'}
ATOMIC = {'pair', 'trigger'}

RACE = {1: 1, 2: 2, 3: 4, 4: 8, 5: 16, 6: 32, 7: 64, 8: 128, 9: 256, 95: 4294967296, 96: 8589934592}
CLASSIC_ALLIANCE = RACE[1] + RACE[3] + RACE[4] + RACE[7]
CLASSIC_HORDE = RACE[2] + RACE[5] + RACE[6] + RACE[8]
RACE_KEYS = {
    'NONE': 0, 'HUMAN': RACE[1], 'ORC': RACE[2], 'DWARF': RACE[3], 'NIGHT_ELF': RACE[4], 'UNDEAD': RACE[5], 'TAUREN': RACE[6], 'GNOME': RACE[7], 'TROLL': RACE[8], 'GOBLIN': RACE[9],
    'SKYBORNE_ALLIANCE': RACE[95], 'ALL_ALLIANCE': CLASSIC_ALLIANCE + RACE[95], 'SKYBORNE_HORDE': RACE[96], 'ALL_HORDE': CLASSIC_HORDE + RACE[96],
}
CLASS_KEYS = {'NONE': 0, 'WARRIOR': 1, 'PALADIN': 2, 'HUNTER': 4, 'ROGUE': 8, 'PRIEST': 16, 'DEATH_KNIGHT': 32, 'SHAMAN': 64, 'MAGE': 128, 'WARLOCK': 256, 'MONK': 512, 'DRUID': 1024, 'ALL_CLASSES': 1503}
NPC_FLAGS = {'NONE': 0, 'GOSSIP': 1, 'QUEST_GIVER': 2, 'VENDOR': 4, 'FLIGHT_MASTER': 8, 'TRAINER': 16, 'SPIRIT_HEALER': 32, 'SPIRIT_GUIDE': 64, 'INNKEEPER': 128, 'BANKER': 256, 'PETITIONER': 512, 'TABARD_DESIGNER': 1024, 'BATTLEMASTER': 2048, 'AUCTIONEER': 4096, 'STABLEMASTER': 8192, 'REPAIR': 16384, 'BARBER': 33554432, 'TRANSMOGRIFIER': 536870912}


def read(path):
    with open(path, encoding="utf-8", errors="replace") as handle:
        return handle.read()


def load_enums():
    enums = {}
    for name in ("quests", "zones", "factions", "professions", "icons", "items", "npcs", "waypoints", "phases"):
        text = read(os.path.join(CORR, "enum", name + ".lua"))
        tokens = tokenize(text)
        i = 0
        while tokens[i][0] != "eof":
            tok = tokens[i]
            if tok[0] == "name" and tok[1] == "constants" and tokens[i + 1][1] == "." and tokens[i + 2][0] == "name" and tokens[i + 3][1] == "=" and tokens[i + 4][1] == "{":
                key = tokens[i + 2][1]
                parser = Parser(tokens, dict(enums), None, i + 4)
                try:
                    enums[key] = parser.expr()
                except SyntaxError as exc:
                    print("enum parse failed", name, key, exc)
                    i += 1
                    continue
                i = parser.i
                continue
            i += 1
    return enums


ENUMS = load_enums()
print("enums:", {k: len(v) if isinstance(v, dict) else v for k, v in ENUMS.items()})

ICONS = ENUMS.get("iconTypes", {})
QUESTIE = dict(ICONS)

BASE_ENV = {
    "QuestieDB": {
        "questKeys": KeyEnum(), "npcKeys": KeyEnum(), "objectKeys": KeyEnum(), "itemKeys": KeyEnum(),
        "raceKeys": RACE_KEYS, "classKeys": CLASS_KEYS, "sortKeys": ENUMS.get("sortKeys", {}), "specialFlags": ENUMS.get("specialFlags", {}),
        "questFlags": ENUMS.get("questFlags", {}), "factionIDs": ENUMS.get("factionIDs", {}), "npcFlags": NPC_FLAGS,
        "waypointPresets": ENUMS.get("waypointPresets", {}), "itemClasses": ENUMS.get("itemClasses", {}), "npcRanks": ENUMS.get("npcRanks", {}),
    },
    "ZoneDB": {"zoneIDs": ENUMS.get("zoneIDs", {})},
    "QuestieProfessions": {"professionKeys": ENUMS.get("professionKeys", {}), "specializationKeys": ENUMS.get("specializationKeys", {}), "rankNames": ENUMS.get("rankNames", {})},
    "Phasing": {"phases": ENUMS.get("phases", {})},
    "Questie": QUESTIE,
    "QuestieCorrections": {},
}

ALL_UNRESOLVED = {}


def make_callhandler(faction):
    def handler(desc, args):
        if desc == "l10n":
            return args[0] if args else None
        if desc == "UnitFactionGroup":
            return faction
        return NotImplemented
    return handler


def function_bodies(tokens):
    bodies = {}
    i = 0
    n = len(tokens)
    while i < n and tokens[i][0] != "eof":
        tok = tokens[i]
        if tok[0] == "name" and tok[1] == "function" and tokens[i + 1][0] == "name":
            j = i + 1
            parts = [tokens[j][1]]
            j += 1
            while tokens[j][0] == "op" and tokens[j][1] in (".", ":"):
                parts.append(tokens[j + 1][1])
                j += 2
            name = parts[-1]
            depth = 0
            while not (tokens[j][0] == "op" and tokens[j][1] == ")"):
                j += 1
            j += 1
            start = j
            depth = 1
            while depth and tokens[j][0] != "eof":
                t = tokens[j]
                if t[0] == "name":
                    if t[1] in ("function", "if", "do"):
                        depth += 1
                    elif t[1] == "end":
                        depth -= 1
                j += 1
            bodies[name] = (start, j - 1)
            i = j
            continue
        i += 1
    return bodies


def run_function(tokens, span, faction, label):
    start, end = span
    env = dict(BASE_ENV)
    handler = make_callhandler(faction)
    i = start
    depth_if = 0
    result = None
    skipping_else = False
    while i < end:
        tok = tokens[i]
        if tok[0] == "name" and tok[1] == "local" and tokens[i + 1][0] == "name" and tokens[i + 2][0] == "op" and tokens[i + 2][1] == "=":
            name = tokens[i + 1][1]
            parser = Parser(tokens, env, handler, i + 3)
            value = parser.expr()
            for key, count in parser.unresolved.items():
                ALL_UNRESOLVED[(label, key)] = ALL_UNRESOLVED.get((label, key), 0) + count
            env[name] = value
            i = parser.i
            continue
        if tok[0] == "name" and tok[1] == "return":
            parser = Parser(tokens, env, handler, i + 1)
            value = parser.expr()
            for key, count in parser.unresolved.items():
                ALL_UNRESOLVED[(label, key)] = ALL_UNRESOLVED.get((label, key), 0) + count
            return value
        if tok[0] == "name" and tok[1] == "if":
            parser = Parser(tokens, env, handler, i + 1)
            cond = parser.expr()
            i = parser.i
            assert tokens[i][1] == "then", tokens[i]
            i += 1
            if isinstance(cond, Unresolved):
                raise RuntimeError("unresolved condition in %s: %r" % (label, cond))
            if cond:
                continue
            depth = 1
            while depth:
                t = tokens[i]
                if t[0] == "name":
                    if t[1] in ("if", "function", "do"):
                        depth += 1
                    elif t[1] == "end":
                        depth -= 1
                    elif t[1] == "else" and depth == 1:
                        i += 1
                        break
                i += 1
            continue
        if tok[0] == "name" and tok[1] in ("else", "end"):
            return result
        i += 1
    return result


def load_base(path, var, fields):
    text = read(path)
    marker = "QuestieDB.%s = [[" % var
    start = text.index(marker) + len(marker)
    end = text.index("]]", start)
    tokens = tokenize(text, start, end)
    assert tokens[0][1] == "return"
    parser = Parser(tokens, {}, None, 1)
    table = parser.expr()
    out = {}
    for entity_id, row in table.items():
        entity = {}
        for index, value in row.items():
            if isinstance(index, int) and 1 <= index <= len(fields):
                entity[fields[index - 1]] = value
        out[entity_id] = entity
    return out


def deep_equal(a, b):
    if isinstance(a, dict) and isinstance(b, dict):
        if set(a.keys()) != set(b.keys()):
            return False
        return all(deep_equal(a[k], b[k]) for k in a)
    return a == b


def patch_list(current, add, remove):
    kept = []
    for value in arr(current):
        if not any(deep_equal(value, r) for r in arr(remove)):
            kept.append(value)
    for value in arr(add):
        if not any(deep_equal(value, k) for k in kept):
            kept.append(value)
    return {i + 1: v for i, v in enumerate(kept)}


def apply_layer(db, layer, shapes, fields, label, stats):
    if not isinstance(layer, dict):
        print("  layer", label, "is not a table:", type(layer))
        return
    fieldset = set(fields)
    for entity_id, changes in layer.items():
        if not isinstance(entity_id, int) or not isinstance(changes, dict):
            continue
        entity = db.get(entity_id)
        if entity is None:
            entity = {}
            db[entity_id] = entity
            stats["new"] = stats.get("new", 0) + 1
        ops = {}
        for key, value in changes.items():
            if not isinstance(key, str):
                stats["badkey"] = stats.get("badkey", 0) + 1
                continue
            if key.endswith("_add") and key[:-4] in fieldset:
                ops.setdefault(key[:-4], {})["add"] = value
            elif key.endswith("_remove") and key[:-7] in fieldset:
                ops.setdefault(key[:-7], {})["remove"] = value
            elif key in fieldset:
                entity[key] = value
            else:
                stats["unknownfield:" + key] = stats.get("unknownfield:" + key, 0) + 1
        for field, operands in ops.items():
            shape = shapes.get(field)
            add = operands.get("add") or {}
            remove = operands.get("remove") or {}
            existing = entity.get(field)
            if not isinstance(existing, dict):
                existing = {}
            if shape in GROUPED:
                result = dict(existing)
                for group in set(list(add.keys()) + list(remove.keys())):
                    if shape == "objectives" and group == 4:
                        if add.get(group):
                            result[group] = add[group]
                        elif remove.get(group) and deep_equal(result.get(group), remove[group]):
                            result.pop(group, None)
                        continue
                    merged = patch_list(existing.get(group), add.get(group), remove.get(group))
                    if merged:
                        result[group] = merged
                    else:
                        result.pop(group, None)
                entity[field] = result
            elif shape in ATOMIC:
                if add:
                    entity[field] = add
                elif remove and deep_equal(existing, remove):
                    entity.pop(field, None)
            else:
                entity[field] = patch_list(existing, add, remove)


def load_functions(path):
    text = read(path)
    tokens = tokenize(text)
    return tokens, function_bodies(tokens)


def build(kind, base_file, base_var, fields, shapes, static_layers, dynamic_layers):
    t0 = time.time()
    db = load_base(os.path.join(ROOT, "data", "Forever", base_file), base_var, fields)
    print("%s base: %d (%.1fs)" % (kind, len(db), time.time() - t0))
    cache = {}
    for rel, func in static_layers:
        path = os.path.join(FOREVER, rel)
        if rel not in cache:
            cache[rel] = load_functions(path)
        tokens, bodies = cache[rel]
        if func not in bodies:
            print("  MISSING function", rel, func, list(bodies))
            continue
        layer = run_function(tokens, bodies[func], "Alliance", rel + ":" + func)
        stats = {}
        apply_layer(db, layer, shapes, fields, rel, stats)
        print("  static %s:%s -> %d entries %s (%.1fs)" % (rel, func, len(layer) if isinstance(layer, dict) else -1, stats, time.time() - t0))
    dynamic = {"Alliance": {}, "Horde": {}}
    for rel, func in dynamic_layers:
        path = os.path.join(FOREVER, rel)
        if rel not in cache:
            cache[rel] = load_functions(path)
        tokens, bodies = cache[rel]
        if func not in bodies:
            print("  MISSING function", rel, func, list(bodies))
            continue
        for faction in ("Alliance", "Horde"):
            layer = run_function(tokens, bodies[func], faction, rel + ":" + func + ":" + faction)
            if not isinstance(layer, dict):
                print("  dynamic", rel, func, faction, "no table")
                continue
            for entity_id, changes in layer.items():
                if isinstance(entity_id, int) and isinstance(changes, dict):
                    dynamic[faction].setdefault(entity_id, []).append(changes)
            print("  dynamic %s:%s:%s -> %d entries" % (rel, func, faction, len(layer)))
    return db, dynamic


def jsonable(value):
    if isinstance(value, Unresolved):
        return {"__unresolved": value.expr}
    if isinstance(value, dict):
        keys = list(value.keys())
        if keys and all(isinstance(k, int) for k in keys) and min(keys) >= 1 and max(keys) <= len(keys) + 8 and max(keys) < 100000 and sorted(keys) == list(range(1, len(keys) + 1)):
            return [jsonable(value[k]) for k in range(1, len(keys) + 1)]
        return {str(k): jsonable(v) for k, v in value.items()}
    if isinstance(value, float) and value == int(value) and abs(value) < 1e15:
        return int(value)
    return value


def dump(name, db, dynamic, shapes, fields):
    out = {}
    for entity_id, entity in db.items():
        out[str(entity_id)] = {k: jsonable(v) for k, v in entity.items()}
    dyn = {}
    for faction, entries in dynamic.items():
        dyn[faction] = {}
        for entity_id, change_list in entries.items():
            base = db.get(entity_id, {})
            copy = {entity_id: json.loads(json.dumps({k: None for k in ()}))}
            temp = {entity_id: dict(base)}
            for changes in change_list:
                apply_layer(temp, {entity_id: changes}, shapes, fields, "dyn", {})
            diff = {}
            for key, value in temp[entity_id].items():
                if key not in base or not deep_equal(base[key], value):
                    diff[key] = jsonable(value)
            if diff:
                dyn[faction][str(entity_id)] = diff
    with open(os.path.join(OUT, name + ".json"), "w", encoding="utf-8") as handle:
        json.dump({"static": out, "dynamic": dyn}, handle, ensure_ascii=False)
    print("wrote", name, len(out), "dynamic A/H:", len(dyn["Alliance"]), len(dyn["Horde"]))


os.makedirs(OUT, exist_ok=True)

quests, quests_dyn = build(
    "quest", "foreverQuestDB.lua", "questData", QUEST_FIELDS, QUEST_SHAPES,
    [("legacy/classicQuestFixes.lua", "Load"), ("legacy/classicQuestReputationFixes.lua", "Load"), ("generated/foreverBaseQuest.lua", "Load"), ("traces/foreverQuestTraces.lua", "Load"), ("traces/foreverQuestRelationTraces.lua", "Load"), ("foreverQuestFixes.lua", "Load")],
    [("legacy/classicQuestFixes.lua", "LoadFactionFixes"), ("traces/foreverQuestDynamicTraces.lua", "LoadDynamic"), ("foreverQuestFixes.lua", "LoadDynamic")],
)
dump("quests", quests, quests_dyn, QUEST_SHAPES, QUEST_FIELDS)

npcs, npcs_dyn = build(
    "npc", "foreverNpcDB.lua", "npcData", NPC_FIELDS, NPC_SHAPES,
    [("legacy/classicNPCFixes.lua", "Load"), ("generated/foreverBaseNpc.lua", "Load"), ("traces/foreverNpcTraces.lua", "Load"), ("foreverNPCFixes.lua", "Load")],
    [("legacy/classicNPCFixes.lua", "LoadFactionFixes"), ("foreverNPCFixes.lua", "LoadDynamic")],
)
dump("npcs", npcs, npcs_dyn, NPC_SHAPES, NPC_FIELDS)

objects, objects_dyn = build(
    "object", "foreverObjectDB.lua", "objectData", OBJECT_FIELDS, OBJECT_SHAPES,
    [("legacy/classicObjectFixes.lua", "Load"), ("generated/foreverBaseObject.lua", "Load"), ("traces/foreverObjectTraces.lua", "Load"), ("foreverObjectFixes.lua", "Load")],
    [("legacy/classicObjectFixes.lua", "LoadFactionFixes"), ("foreverObjectFixes.lua", "LoadDynamic")],
)
dump("objects", objects, objects_dyn, OBJECT_SHAPES, OBJECT_FIELDS)

items, items_dyn = build(
    "item", "foreverItemDB.lua", "itemData", ITEM_FIELDS, ITEM_SHAPES,
    [("legacy/classicItemFixes.lua", "Load"), ("legacy/itemStartFixes.lua", "LoadAutomaticQuestStarts"), ("generated/foreverBaseItem.lua", "Load"), ("traces/foreverItemTraces.lua", "Load"), ("foreverItemFixes.lua", "Load")],
    [("legacy/classicItemFixes.lua", "LoadFactionFixes"), ("foreverItemFixes.lua", "LoadDynamic")],
)
dump("items", items, items_dyn, ITEM_SHAPES, ITEM_FIELDS)

with open(os.path.join(OUT, "enums.json"), "w", encoding="utf-8") as handle:
    json.dump({k: jsonable(v) for k, v in ENUMS.items()}, handle, ensure_ascii=False)

print("\nUNRESOLVED (top):")
for (label, key), count in sorted(ALL_UNRESOLVED.items(), key=lambda kv: -kv[1])[:60]:
    print("  %6d  %s  %s" % (count, label, key[:120]))
