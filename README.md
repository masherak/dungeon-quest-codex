<img src="branding/logo-400.png" alt="Dungeon Quest Codex logo" width="120">

# Dungeon Quest Codex

Every dungeon and raid quest of **WoW Forever** in one window: what you have done, what is left, the whole quest chain step by step, where to pick it up and what to do inside.

**[Download on CurseForge](https://www.curseforge.com/wow/addons/dungeon-quest-codex-dungeon-raid-quests-guide)**

![The window with the quests of Blackrock Depths](docs/images/overview.jpg)

- 489 quests for 35 dungeons and dungeon wings and 3 raids, each with your own progress
- the state of every quest, and the reason when it is locked: level, an earlier quest, reputation, an item or a profession
- full quest chains with a check mark for every step, including the key and attunement chains
- quest givers, turn-ins and entrances with map pins, TomTom is supported but not needed
- 444 written tips: where the boss, chest or item is, what to bring and what people often miss
- English and Czech

| Quest chains | What to do inside |
| --- | --- |
| ![A quest chain with finished steps](docs/images/chain.jpg) | ![Tips for a quest](docs/images/tips.jpg) |

## Install

The easiest way is the CurseForge app: install [Dungeon Quest Codex](https://www.curseforge.com/wow/addons/dungeon-quest-codex-dungeon-raid-quests-guide) there and the app also keeps it up to date.

To install it by hand, download the package from CurseForge or from the [releases](https://github.com/masherak/dungeon-quest-codex/releases), unpack the folder `DungeonQuestCodex` into `World of Warcraft/_forever_/Interface/AddOns` and restart the game.

Open the window with `/dqc` or with the minimap button.

| Command | What it does |
| --- | --- |
| `/dqc` | opens or closes the window |
| `/dqc deadmines` | opens a dungeon by name |
| `/dqc options` | opens the settings |
| `/dqc minimap` | shows or hides the minimap button |
| `/dqc reset` | moves the window back to the middle |

## Found a mistake?

Open an issue with the name of the quest or with the quest ID from the bottom of the quest page, and say what is different in the game.

## What is in the repository

| Folder | Content |
| --- | --- |
| `DungeonQuestCodex` | the addon, exactly as it is released |
| `scripts` | builds the quest data, the pictures and the release package |
| `tests` | a simulation of the game client that opens every dungeon and quest in all languages |
| `dev` | small helpers for checks inside the game |
| `curseforge` | the texts of the CurseForge page |

### Change a tip or a translation

The files in `DungeonQuestCodex/Data` are generated, so do not edit them by hand.

- English tips: `scripts/notes_*.py`
- Czech tips: `scripts/notes_csCZ_*.txt`, one line per quest in the form `id|text`
- labels of the window: `DungeonQuestCodex/Locales`
- dungeons, bosses and manual corrections: `scripts/gen_defs.py`

A new language needs one file in `Locales` and one set of `scripts/notes_<language>_*.txt`.

### Build the data

The source data is not part of this repository. It belongs into the ignored folder `cache`:

| File | Where it comes from |
| --- | --- |
| `cache/out/*.json` | `scripts/build_db.py <QuestieDB checkout> cache/out` and `scripts/questie_meta.py <Questie checkout> cache/out` |
| `cache/out/wowhead_dungeon_quests.txt` | a list of dungeon quests for cross-checking, `id,level,required level,side,type,class,status` separated by spaces, grouped by `#category` |
| `cache/questiedb/support` | the folder `support` of [QuestieDB](https://github.com/Questie/QuestieDB) |
| `cache/db2/*.csv` | the client tables `UiMap` and `DungeonEncounter`, for the tests also `UiTextureAtlasElement` and `UiTextureAtlasMember`, exported from [wago.tools](https://wago.tools/db2) |
| `cache/apidata.lua` | `scripts/make_apidata.py <Resources folder>` of the `forever` branch of [BlizzardInterfaceResources](https://github.com/Ketho/BlizzardInterfaceResources) |

Then run:

```sh
python3 scripts/gen.py
```

### Test and release

The tests need Lua 5.1 and `cache/apidata.lua`. The release script runs them, then writes the package and the texts for CurseForge into `dist`:

```sh
tests/run_all.sh
python3 scripts/release.py
```

A tag publishes the version:

1. Raise `## Version` in `DungeonQuestCodex/DungeonQuestCodex.toc` and describe the version in `CHANGELOG.md`. The supported game versions come from `## Interface`.
2. Run `python3 scripts/release.py`, then commit and push.
3. Put the tag `release/<version>` on that commit and push it.

The workflow `ADDON_RELEASE` checks that the tag fits the version, builds the package with the [BigWigs packager](https://github.com/BigWigsMods/packager), compares it with the folder `DungeonQuestCodex` and uploads it to CurseForge and to the releases on GitHub. CurseForge needs the repository secret `CF_API_TOKEN` with a token from the [CurseForge settings](https://authors.curseforge.com/#/settings/api-tokens). Without it the workflow stops before anything is published; add the secret and run the workflow again.

`scripts/make_logo.py` and `scripts/make_gallery.py` draw the pictures and need Pillow.

## Credits and licence

Quest data is based on [QuestieDB](https://github.com/Questie/QuestieDB) and [Questie](https://github.com/Questie/Questie), thank you to everyone who works on them. Dungeon Quest Codex is a separate project and is not made or endorsed by the Questie team.

Released under the [GNU General Public License version 3](LICENSE). World of Warcraft and its quest texts, names and artwork belong to Blizzard Entertainment.
