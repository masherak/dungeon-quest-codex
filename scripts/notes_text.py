import glob
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))


def languages():
    found = set()
    for path in glob.glob(os.path.join(HERE, "notes_*_[0-9].txt")):
        found.add(re.match(r"notes_(\w+)_\d\.txt$", os.path.basename(path)).group(1))
    return sorted(found)


def load(code):
    dungeons, quests, problems = {}, {}, []
    for path in sorted(glob.glob(os.path.join(HERE, "notes_%s_[0-9].txt" % code))):
        with open(path, encoding="utf-8") as handle:
            for number, line in enumerate(handle, 1):
                line = line.rstrip("\n")
                if not line:
                    continue
                where = "%s:%d" % (os.path.basename(path), number)
                same = re.match(r"^(\d+)=(\d+)$", line)
                if same:
                    target = int(same.group(2))
                    if target not in quests:
                        problems.append("%s refers to %d, which has no text yet" % (where, target))
                        continue
                    key, text = int(same.group(1)), quests[target]
                else:
                    head, _, text = line.partition("|")
                    if not text or text != text.strip():
                        problems.append("%s has no usable text" % where)
                        continue
                    key = int(head) if head.isdigit() else head
                store = quests if isinstance(key, int) else dungeons
                if key in store:
                    problems.append("%s repeats %s" % (where, key))
                store[key] = text
    return dungeons, quests, problems


def numbers(text):
    return sorted(re.findall(r"\d+(?:\.\d+)?", re.sub(r"(?<=\d)[ ,](?=\d{3}\b)", "", text)))


def compare(code, base_dungeons, base_quests, dungeons, quests):
    problems = []
    for base, other in ((base_dungeons, dungeons), (base_quests, quests)):
        for key, text in base.items():
            if key not in other:
                problems.append("%s misses the note %s" % (code, key))
            elif numbers(text) != numbers(other[key]):
                problems.append("%s note %s has other numbers: %s instead of %s" % (code, key, numbers(other[key]), numbers(text)))
        for key in other:
            if key not in base:
                problems.append("%s has an extra note %s" % (code, key))
    return problems
