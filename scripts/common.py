import json
import os

from paths import OUT

ALLIANCE_MASK = 1 + 4 + 8 + 64 + 4294967296
HORDE_MASK = 2 + 16 + 32 + 128 + 8589934592
CLASS_NAMES = {1: "WARRIOR", 2: "PALADIN", 4: "HUNTER", 8: "ROGUE", 16: "PRIEST", 64: "SHAMAN", 128: "MAGE", 256: "WARLOCK", 1024: "DRUID"}
RACE_NAMES = {1: "Human", 2: "Orc", 4: "Dwarf", 8: "Night Elf", 16: "Undead", 32: "Tauren", 64: "Gnome", 128: "Troll", 256: "Goblin", 4294967296: "Skyborne (A)", 8589934592: "Skyborne (H)"}


def load(name):
    with open(os.path.join(OUT, name + ".json"), encoding="utf-8") as handle:
        data = json.load(handle)
    return data


class DB:
    def __init__(self):
        q = load("quests")
        n = load("npcs")
        o = load("objects")
        i = load("items")
        self.quests = {int(k): v for k, v in q["static"].items()}
        self.quests_dyn = {f: {int(k): v for k, v in d.items()} for f, d in q["dynamic"].items()}
        self.npcs = {int(k): v for k, v in n["static"].items()}
        self.npcs_dyn = {f: {int(k): v for k, v in d.items()} for f, d in n["dynamic"].items()}
        self.objects = {int(k): v for k, v in o["static"].items()}
        self.objects_dyn = {f: {int(k): v for k, v in d.items()} for f, d in o["dynamic"].items()}
        self.items = {int(k): v for k, v in i["static"].items()}
        self.items_dyn = {f: {int(k): v for k, v in d.items()} for f, d in i["dynamic"].items()}
        with open(os.path.join(OUT, "enums.json"), encoding="utf-8") as handle:
            self.enums = json.load(handle)
        self.zone_names = {}
        for name, value in self.enums["zoneIDs"].items():
            self.zone_names.setdefault(value, name)

    def quest(self, qid, faction=None):
        base = self.quests.get(qid)
        if base is None:
            return None
        if faction and qid in self.quests_dyn.get(faction, {}):
            merged = dict(base)
            merged.update(self.quests_dyn[faction][qid])
            return merged
        return base


def group(value, index):
    if value is None:
        return []
    if isinstance(value, list):
        if index - 1 < len(value):
            got = value[index - 1]
            return got if isinstance(got, list) else ([] if got is None else [got])
        return []
    if isinstance(value, dict):
        got = value.get(str(index))
        if got is None:
            return []
        if isinstance(got, dict):
            return [got[k] for k in sorted(got, key=lambda x: int(x))]
        return got if isinstance(got, list) else [got]
    return []


def ids(value):
    out = []
    for entry in value or []:
        if isinstance(entry, int):
            out.append(entry)
        elif isinstance(entry, list) and entry and isinstance(entry[0], int):
            out.append(entry[0])
        elif isinstance(entry, dict):
            first = entry.get("1")
            if isinstance(first, int):
                out.append(first)
    return out


def side(races):
    if not races:
        return "B"
    a = races & ALLIANCE_MASK
    h = races & HORDE_MASK
    if a and not h:
        return "A"
    if h and not a:
        return "H"
    return "B"


def classes(mask):
    if not mask:
        return []
    return [name for bit, name in CLASS_NAMES.items() if mask & bit]


def spawn_zones(entity, field="spawns"):
    spawns = entity.get(field)
    zones = set()
    if isinstance(spawns, dict):
        for key in spawns:
            try:
                zones.add(int(key))
            except ValueError:
                pass
    elif isinstance(spawns, list):
        for index, value in enumerate(spawns):
            if value:
                zones.add(index + 1)
    zone = entity.get("zoneID")
    if isinstance(zone, int) and zone:
        zones.add(zone)
    return zones
