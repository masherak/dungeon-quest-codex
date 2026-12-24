import json
import os
import re
import subprocess
import sys
import zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paths import ADDON, ROOT

FOLDER = os.path.basename(ADDON)
LISTING = os.path.join(ROOT, "curseforge")
SUMMARY_LIMIT = 256


def read(*parts):
    with open(os.path.join(*parts), encoding="utf-8") as handle:
        return handle.read()


def toc_field(name):
    return re.search(r"^## %s: (.*)$" % name, read(ADDON, FOLDER + ".toc"), re.M).group(1).strip()


def facts():
    entries = re.findall(r"^\{key=.*$", read(ADDON, "Data", "Dungeons.lua"), re.M)
    quests = set()
    for line in entries:
        quests.update(re.search(r"quests=\{([\d,]*)\}", line).group(1).split(","))
    quests.discard("")
    raids = sum("raid=true" in line for line in entries)
    return {
        "NAME": toc_field("Title"),
        "SLASH": re.search(r'SLASH_\w+1 = "/(\w+)"', read(ADDON, "Core", "Commands.lua")).group(1),
        "QUESTS": len(quests),
        "DUNGEONS": len(entries) - raids,
        "RAIDS": raids,
        "NOTES": len(re.findall(r"^\[\d+\]=", read(ADDON, "Data", "Notes_enUS.lua"), re.M)),
    }


def fill(text, values):
    for key, value in values.items():
        text = text.replace("{%s}" % key, str(value))
    left = re.findall(r"\{[A-Z]+\}", text)
    if left:
        sys.exit("unfilled placeholders: %s" % left)
    return text


def gallery(values):
    return json.loads(fill(read(LISTING, "gallery.json"), values))


def changes(version):
    found = re.search(r"^## %s\n(.*?)(?=^## |\Z)" % re.escape(version), read(ROOT, "CHANGELOG.md"), re.S | re.M)
    if not found:
        sys.exit("CHANGELOG.md has no section for version " + version)
    return "## %s\n%s\n" % (version, found.group(1).rstrip())


def pack(archive):
    listed = [line.strip().replace("\\", "/") for line in read(ADDON, FOLDER + ".toc").splitlines() if line.strip() and not line.startswith("#")]
    missing = [name for name in listed if not os.path.exists(os.path.join(ADDON, name))]
    if missing:
        sys.exit("the toc lists missing files: %s" % missing)
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as bundle:
        for root, dirs, files in os.walk(ADDON):
            dirs.sort()
            for name in sorted(files):
                if not name.startswith("."):
                    path = os.path.join(root, name)
                    bundle.write(path, os.path.relpath(path, ROOT))
    with zipfile.ZipFile(archive) as bundle:
        assert bundle.testzip() is None
        return len(bundle.namelist())


def main():
    target = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "dist")
    version, values = toc_field("Version"), facts()
    summary = read(LISTING, "summary.txt").strip()
    if len(summary) > SUMMARY_LIMIT:
        sys.exit("the summary is longer than %d characters" % SUMMARY_LIMIT)
    texts = {
        "summary.txt": summary + "\n",
        "description.md": fill(read(LISTING, "description.md"), values),
        "changelog.md": changes(version),
    }
    subprocess.run([os.path.join(ROOT, "tests", "run_all.sh")], check=True)
    os.makedirs(target, exist_ok=True)
    for name, text in texts.items():
        with open(os.path.join(target, name), "w", encoding="utf-8") as handle:
            handle.write(text)
    archive = os.path.join(target, "%s-%s.zip" % (FOLDER, version))
    print("%s: %d files" % (archive, pack(archive)))


if __name__ == "__main__":
    main()
