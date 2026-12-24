import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "DungeonQuestCodex")
CACHE = os.environ.get("DQC_CACHE") or os.path.join(ROOT, "cache")
OUT = os.path.join(CACHE, "out")
DB2 = os.path.join(CACHE, "db2")
QUESTIEDB = os.path.join(CACHE, "questiedb")


def lua(name):
    own = os.path.join(CACHE, "bin", name)
    if os.path.exists(own):
        return own
    return shutil.which(name + "5.1") or shutil.which(name) or name
