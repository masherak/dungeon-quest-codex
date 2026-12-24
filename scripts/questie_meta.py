import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from luadata import Parser, Unresolved, tokenize

QUESTIE = sys.argv[1]
OUT = sys.argv[2]

ENV = {
    "Expansions": {"Era": 1, "Tbc": 2, "Wotlk": 3, "Cata": 4, "MoP": 5, "Current": 1},
    "HIDE_ON_MAP": "HIDE_ON_MAP",
    "Questie": {"IsSoD": False, "IsSoM": False, "IsEra": False, "IsForever": True, "IsHardcore": False, "IsAnniversary": False, "IsAnniversaryEra": False, "IsAnniversaryHardcore": False, "IsTBC": False, "IsWotlk": False, "IsCata": False, "IsMoP": False, "IsClassic": False, "IsTitanReforged": False},
}


def handler(desc, args):
    if desc == "l10n":
        return args[0] if args else None
    return NotImplemented


def read(path):
    with open(path, encoding="utf-8", errors="replace") as handle:
        return handle.read()


def parse_local_table(path, name):
    text = read(path)
    tokens = tokenize(text)
    for i, tok in enumerate(tokens):
        if tok[0] == "name" and tok[1] == name and tokens[i + 1][1] == "=" and tokens[i + 2][1] == "{":
            parser = Parser(tokens, ENV, handler, i + 2)
            value = parser.expr()
            return value, parser.unresolved
    raise RuntimeError("table %s not found in %s" % (name, path))


def parse_member_table(path, owner, name):
    text = read(path)
    tokens = tokenize(text)
    for i, tok in enumerate(tokens):
        if tok[0] == "name" and tok[1] == owner and tokens[i + 1][1] == "." and tokens[i + 2][1] == name and tokens[i + 3][1] == "=" and tokens[i + 4][1] == "{":
            parser = Parser(tokens, ENV, handler, i + 4)
            value = parser.expr()
            return value, parser.unresolved
    raise RuntimeError("table %s.%s not found in %s" % (owner, name, path))


corr = os.path.join(QUESTIE, "Database", "Corrections")

blacklist, unresolved = parse_local_table(os.path.join(corr, "QuestieQuestBlacklist.lua"), "questsToBlacklist")
print("blacklist entries", len(blacklist), "unresolved", dict(list(unresolved.items())[:10]))
black = {}
for qid, value in blacklist.items():
    if isinstance(value, Unresolved):
        black[qid] = "unresolved:" + value.expr
    elif value is True:
        black[qid] = True
    elif value == "HIDE_ON_MAP":
        black[qid] = "HIDE_ON_MAP"

phases, unresolved = parse_local_table(os.path.join(corr, "ContentPhases", "Forever.lua"), "questsToBlacklistByPhase")
phase_of = {}
for phase, quests in phases.items():
    if isinstance(quests, dict):
        for qid in quests:
            phase_of[qid] = phase
print("phase entries", {p: len(q) for p, q in phases.items() if isinstance(q, dict)})

tags, unresolved = parse_member_table(os.path.join(corr, "questTagInfoCorrections.lua"), "_QuestieDB", "questTagCorrections")
tagmap = {}
for qid, value in tags.items():
    if isinstance(value, dict) and 1 in value:
        tagmap[qid] = [value.get(1), value.get(2)]
print("tags", len(tagmap), "unresolved", dict(list(unresolved.items())[:10]))
from collections import Counter
print(Counter(v[1] for v in tagmap.values()))

with open(os.path.join(OUT, "questie_meta.json"), "w", encoding="utf-8") as handle:
    json.dump({"blacklist": {str(k): v for k, v in black.items()}, "phase": {str(k): v for k, v in phase_of.items()}, "tags": {str(k): v for k, v in tagmap.items()}}, handle)
