import argparse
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


def check_files():
    listed = [line.strip().replace("\\", "/") for line in read(ADDON, FOLDER + ".toc").splitlines() if line.strip() and not line.startswith("#")]
    missing = [name for name in listed if not os.path.exists(os.path.join(ADDON, name))]
    if missing:
        sys.exit("the toc lists missing files: %s" % missing)


def pack(archive):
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


def listing(version):
    summary = read(LISTING, "summary.txt").strip()
    if len(summary) > SUMMARY_LIMIT:
        sys.exit("the summary is longer than %d characters" % SUMMARY_LIMIT)
    return {
        "summary.txt": summary + "\n",
        "description.md": fill(read(LISTING, "description.md"), facts()),
        "changelog.md": changes(version),
    }


def arguments():
    parser = argparse.ArgumentParser(description="Test the addon and write the release package and the CurseForge texts.")
    parser.add_argument("target", nargs="?", default=os.path.join(ROOT, "dist"), help="folder for the result")
    parser.add_argument("--tag", help="only check that this release tag fits the version and write the texts")
    return parser.parse_args()


def main():
    options = arguments()
    version = toc_field("Version")
    if options.tag and options.tag != "release/" + version:
        sys.exit("the tag %s does not fit version %s in the toc" % (options.tag, version))
    texts = listing(version)
    check_files()
    if not options.tag:
        subprocess.run([os.path.join(ROOT, "tests", "run_all.sh")], check=True)
    os.makedirs(options.target, exist_ok=True)
    for name, text in texts.items():
        with open(os.path.join(options.target, name), "w", encoding="utf-8") as handle:
            handle.write(text)
    if options.tag:
        print("version %s is ready to be packaged" % version)
        return
    archive = os.path.join(options.target, "%s-%s.zip" % (FOLDER, version))
    print("%s: %d files" % (archive, pack(archive)))


if __name__ == "__main__":
    main()
