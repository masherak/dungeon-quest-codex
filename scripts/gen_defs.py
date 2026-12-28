CLASSIC_ART = {
    389: 131862, 43: 131882, 36: 131833, 33: 131869, 48: 131823, 34: 131870, 90: 131841, 47: 131865, 189: 131852, 129: 131864,
    70: 131876, 209: 131885, 349: 131850, 109: 131872, 230: 131824, 229: 131825, 429: 131835, 329: 131871, 289: 131868, 249: 131863,
}
NEW_ART = {
    2959: 7963775, 2998: 7963777, 2999: 7963782, 3065: 7963781, 2970: 7963741, 2974: 7963784, 2994: 7963734, 3001: 7963783, 3039: 7963780,
    3052: 7963774, 2981: 7963778,
}

BRM = [[51, 34.8, 85.3], [46, 29.4, 38.3]]

DUNGEONS = [
    {"key": "RFC", "name": "Ragefire Chasm", "map": 389, "act": 798, "min": 13, "max": 18, "areas": [2437], "ent": [[1637, 52.6, 49.0]], "side": "H"},
    {"key": "HOT", "name": "Hall of Thanes", "map": 3065, "act": 1984, "min": 13, "max": 20, "areas": [16919], "ent": [[1537, 27.63, 47.83]], "new": True, "side": "A"},
    {"key": "WC", "name": "Wailing Caverns", "map": 43, "act": 796, "min": 15, "max": 24, "areas": [718], "ent": [[17, 46.0, 36.5]]},
    {"key": "ROL", "name": "Ruins of Lordaeron", "map": 2999, "act": 1982, "min": 15, "max": 22, "areas": [16611, 16612, 16614, 16615, 16617], "ent": [[1497, 72.41, 11.37]], "new": True},
    {"key": "VC", "name": "Deadmines", "map": 36, "act": 799, "min": 17, "max": 26, "areas": [1581, 10029], "ent": [[40, 42.5, 71.7]]},
    {"key": "SFK", "name": "Shadowfang Keep", "map": 33, "act": 800, "min": 20, "max": 30, "areas": [209, 10014, 10015, 10016, 10017, 10018, 10019], "ent": [[130, 44.8, 67.8]]},
    {"key": "BFD", "name": "Blackfathom Deeps", "map": 48, "act": 801, "min": 24, "max": 32, "areas": [719, 10020, 10021], "ent": [[331, 14.5, 14.2]]},
    {"key": "STOCK", "name": "Stormwind Stockades", "map": 34, "act": 802, "min": 24, "max": 32, "areas": [717], "ent": [[1519, 52.41, 70.01]], "side": "A"},
    {"key": "ESW", "name": "Excavation Site: Wetlands", "map": 2998, "act": 1981, "min": 26, "max": 33, "areas": [16732, 16877, 16878, 16879, 16880], "ent": [[11, 47.79, 56.16]], "new": True},
    {"key": "DAL", "name": "City of Dalaran", "map": 2959, "act": 1983, "min": 28, "max": 35, "areas": [16544, 16558, 16559, 16562], "ent": [[130, 69.3, 45.6]], "new": True},
    {"key": "GNOMER", "name": "Gnomeregan", "map": 90, "act": 803, "min": 29, "max": 38, "areas": [721, 133, 10030, 10031, 10032], "sortareas": [721, 133], "ent": [[1, 24.3, 39.8]]},
    {"key": "RFK", "name": "Razorfen Kraul", "map": 47, "act": 804, "min": 29, "max": 38, "areas": [491, 1717], "ent": [[17, 42.9, 90.2]]},
    {"key": "SMGY", "name": "Scarlet Monastery - Graveyard", "short": "Scarlet Graveyard", "map": 189, "act": 805, "min": 30, "max": 38, "areas": [], "ent": [[85, 82.6, 33.8]], "group": "SM", "wing": "GY"},
    {"key": "SMLIB", "name": "Scarlet Monastery - Library", "short": "Scarlet Library", "map": 189, "act": 829, "min": 33, "max": 41, "areas": [], "ent": [[85, 82.6, 33.8]], "group": "SM", "wing": "LIB"},
    {"key": "DC", "name": "The Drowned City", "map": 2970, "act": 1985, "min": 35, "max": 42, "areas": [16550], "ent": [[33, 21.24, 27.81]], "new": True},
    {"key": "SMARM", "name": "Scarlet Monastery - Armory", "short": "Scarlet Armory", "map": 189, "act": 827, "min": 36, "max": 44, "areas": [], "ent": [[85, 82.6, 33.8]], "group": "SM", "wing": "ARM"},
    {"key": "RFD", "name": "Razorfen Downs", "map": 129, "act": 806, "min": 37, "max": 46, "areas": [722], "ent": [[17, 49.0, 93.9]]},
    {"key": "SMCATH", "name": "Scarlet Monastery - Cathedral", "short": "Scarlet Cathedral", "map": 189, "act": 828, "min": 38, "max": 46, "areas": [], "ent": [[85, 82.6, 33.8]], "group": "SM", "wing": "CATH"},
    {"key": "KS", "name": "Krol'dok Stronghold", "map": 3039, "act": 1986, "min": 40, "max": 47, "areas": [16842], "ent": [[16591, 37.45, 37.3]], "new": True},
    {"key": "ULD", "name": "Uldaman", "map": 70, "act": 807, "min": 41, "max": 51, "areas": [1337, 1517, 10033], "ent": [[3, 44.6, 12.1], [3, 65.2, 43.5]]},
    {"key": "ZF", "name": "Zul'Farrak", "map": 209, "act": 808, "min": 44, "max": 54, "areas": [1176, 978], "ent": [[440, 38.7, 20.1]]},
    {"key": "MARA", "name": "Maraudon", "map": 349, "act": 809, "min": 46, "max": 55, "areas": [2100, 10000], "ent": [[405, 29.1, 62.5]]},
    {"key": "AP", "name": "Alcaz Prison", "map": 2994, "act": 1980, "min": 48, "max": 55, "areas": [16620], "ent": [[15, 75.27, 14.09]], "new": True},
    {"key": "ST", "name": "Sunken Temple", "map": 109, "act": 810, "min": 50, "max": 60, "areas": [1477, 1417], "ent": [[8, 69.9, 53.5]]},
    {"key": "BRD", "name": "Blackrock Depths", "map": 230, "act": 811, "min": 52, "max": 60, "areas": [1584, 1585, 17803], "ent": BRM},
    {"key": "DME", "name": "Dire Maul (East)", "map": 429, "act": 813, "min": 54, "max": 60, "areas": [], "ent": [[357, 64.8, 30.2]], "group": "DM", "wing": "E"},
    {"key": "LBRS", "name": "Lower Blackrock Spire", "map": 229, "act": 812, "min": 55, "max": 60, "areas": [], "ent": BRM, "group": "BRS", "wing": "L"},
    {"key": "BMH", "name": "Blackmaw Hold", "map": 2974, "act": 1979, "min": 55, "max": 60, "areas": [16554], "ent": [[16, 38.58, 33.22]], "new": True},
    {"key": "DMW", "name": "Dire Maul (West)", "map": 429, "act": 814, "min": 56, "max": 60, "areas": [], "ent": [[357, 60.3, 30.2]], "group": "DM", "wing": "W"},
    {"key": "DMN", "name": "Dire Maul (North)", "map": 429, "act": 815, "min": 56, "max": 60, "areas": [], "ent": [[357, 62.5, 24.9]], "group": "DM", "wing": "N"},
    {"key": "STRATM", "name": "Stratholme (Main Gate)", "map": 329, "act": 816, "min": 58, "max": 60, "areas": [], "ent": [[139, 26.52, 10.36]], "group": "STRAT", "wing": "M"},
    {"key": "STRATS", "name": "Stratholme (Service Gate)", "map": 329, "act": 1603, "min": 58, "max": 60, "areas": [], "ent": [[139, 41.45, 17.74]], "group": "STRAT", "wing": "S"},
    {"key": "SCHOLO", "name": "Scholomance", "map": 289, "act": 797, "min": 58, "max": 60, "areas": [2057, 10011, 10012, 10013], "ent": [[28, 69.7, 73.2]]},
    {"key": "SHT", "name": "The Shaper's Terrace", "map": 3001, "act": 1978, "min": 58, "max": 60, "areas": [16667], "ent": [[490, 48.0, 6.03]], "new": True},
    {"key": "UBRS", "name": "Upper Blackrock Spire", "map": 229, "act": 837, "min": 59, "max": 60, "areas": [], "ent": BRM, "group": "BRS", "wing": "U", "players": 10},
    {"key": "ONY", "name": "Onyxia's Lair", "map": 249, "act": 838, "min": 60, "max": 60, "areas": [2159], "ent": [[15, 52.6, 76.8]], "raid": True, "players": 40},
    {"key": "BD", "name": "The Barrow Deeps", "short": "Barrow Deeps", "map": 3052, "act": 1988, "min": 60, "max": 60, "areas": [16871], "ent": [[616, 70.0, 62.0], [618, 51.0, 47.0]], "new": True, "raid": True, "players": 10},
    {"key": "HS", "name": "Hyjal Summit", "map": 2981, "act": 1987, "min": 60, "max": 60, "areas": [16597], "ent": [[616, 89.8, 32.7]], "new": True, "raid": True, "players": 20},
]

GROUP_AREAS = {
    "SM": [796, 6109, 6386, 10008, 10009, 10010],
    "DM": [2557, 10022, 10023, 10024, 10025, 10026, 10027],
    "BRS": [1583, 10003, 10004, 10005, 10006, 10007, 17804],
    "STRAT": [2017, 10001],
}

DM_AREA_WING = {10022: "N", 10023: "W", 10024: "W", 10025: "W", 10026: "E", 10027: "E"}

EXTRA = {
    "HOT": [98423],
    "VC": [373, 1654, 95036],
    "SFK": [1654, 95036, 1740, 78261, 78270],
    "BFD": [1740, 1442, 95042],
    "ROL": [97290],
    "AP": [95264],
    "RFK": [1701, 1838, 79360, 96264],
    "ULD": [1956],
    "ZF": [80411, 82084],
    "MARA": [81790],
    "ST": [4143, 4146, 8232, 8236, 8253, 8257, 8413, 8418, 8422, 8425, 9053, 96088],
    "BRD": [8961, 96075],
    "BMH": [96088, 99187],
    "SHT": [96088, 99019, 99020, 99025],
    "SCHOLO": [7629, 7647, 97185, 97169, 96087, 8258, 5505, 5511, 99036, 99039, 99042],
    "ONY": [6502, 6602, 7490, 7495, 7509],
    "BD": [96265, 96266, 97252, 97267, 97269, 96769, 97272, 97273],
    "HS": [96494],
}

GROUP_EXTRA = {
    "SM": [1951, 78676, 79946, 79963, 79970],
    "DM": [5526, 7581, 7631, 7643, 7644, 96076, 97182, 97183, 7649, 7650, 7651, 99008, 99010, 99015, 99027, 99030, 99033],
    "BRS": [5103, 8961, 8994, 8996, 96075, 5306, 84377, 97883, 98969, 98970, 98974],
    "STRAT": [5464, 8946, 7642, 97179, 84330, 96087, 5305, 5307, 98979, 98981, 99004],
}

FACTIONS = {72: "Stormwind", 576: "Timbermaw Hold", 2819: "The Watchers"}

CHAIN_EXTRA = [*range(84195, 84211), 97414, 97450, 5164, 5166, 5167, 100282]

MANUAL_QUESTS = {
    96087: {
        "name": "In Demand - Plague Records",
        "startedBy": [[227853]],
        "finishedBy": [[227853]],
        "requiredLevel": 60,
        "questLevel": 60,
        "requiredRaces": 0,
        "requiredClasses": 0,
        "zoneOrSort": 33,
        "objectivesText": ["Acquire the Headmaster's Records from Darkmaster Gandling in the Scholomance, the Grain Shipment Orders from Baron Rivendare in Stratholme and Dathrohan's Correspondence from Grand Crusader Dathrohan in the Scarlet Bastion of Stratholme, and bring them to Pix Xizzix in Booty Bay."],
        "objectives": {"1": [[1853], [10440], [10812]]},
    },
}

WINGS = {
    1048: ["LIB", "ARM", "CATH"], 1053: ["LIB", "ARM", "CATH"], 1049: ["LIB"], 1050: ["LIB"], 1160: ["LIB"],
    1113: ["GY", "LIB", "ARM", "CATH"], 1051: ["GY"], 96800: ["LIB"], 1951: ["LIB"], 78676: ["GY", "LIB"],
    79946: ["CATH"], 79963: ["CATH"], 79970: ["CATH"],

    4701: ["L"], 4724: ["L"], 4729: ["L"], 4862: ["L"], 4866: ["L"], 4867: ["L"], 4981: ["L"], 4982: ["L"], 4983: ["L"],
    5001: ["L"], 5002: ["L"], 5081: ["L"], 4903: ["L"], 4742: ["L"], 4743: ["L", "U"], 4788: ["L"], 5089: ["L"],
    5102: ["U"], 4764: ["U"], 4765: ["U"], 4766: ["U"], 4768: ["U"], 4769: ["U"], 4734: ["U"], 4735: ["U"], 4907: ["U"],
    5047: ["U"], 4974: ["U"], 6569: ["U"], 6602: ["U"], 6502: ["U"], 5160: ["U"], 5127: ["U"], 8966: ["L"], 8989: ["L"],
    8995: ["U"], 98325: ["L", "U"], 5103: ["L"], 8961: ["U"], 8994: ["L", "U"], 8996: ["U"], 96075: ["L", "U"],
    5306: ["L"], 84377: ["U"], 97883: ["U"], 98969: ["U"], 98970: ["U"], 98974: ["U"],

    5122: ["M"], 5125: ["M", "S"], 5212: ["M", "S"], 5213: ["S"], 5214: ["M"], 5243: ["M", "S"], 5251: ["M"], 5262: ["M"],
    5263: ["S"], 5282: ["M", "S"], 5463: ["S"], 5464: ["S"], 5848: ["M"], 6163: ["S"], 8945: ["S"], 8946: ["S"],
    8968: ["M"], 8991: ["M"], 7642: ["M", "S"], 97179: ["M", "S"], 84330: ["S"], 96087: ["M", "S"],
    5305: ["M"], 5307: ["S"], 98979: ["M", "S"], 98981: ["M", "S"], 99004: ["M", "S"],

    1193: ["N"], 7703: ["N", "W"], 5518: ["N"], 5519: ["N"], 5525: ["N"], 7429: ["N"], 5528: ["N"], 7441: ["E"],
    7461: ["W"], 7877: ["W"], 7463: ["E"], 7481: ["W", "N"], 7482: ["W", "N"], 7483: ["W", "N"], 7484: ["W", "N"], 7485: ["W", "N"],
    98685: ["W", "N"], 7488: ["E"], 7489: ["E"], 7492: ["E"], 7494: ["E"],
    7498: ["W", "N"], 7499: ["W", "N"], 7500: ["W", "N"], 7501: ["W", "N"], 7502: ["W", "N"], 7503: ["W", "N"], 7504: ["W", "N"],
    7505: ["W", "N"], 7506: ["W", "N"], 7507: ["W", "N"], 7508: ["W", "N"],
    8948: ["W", "N"], 8949: ["W", "N"], 8950: ["W"], 8967: ["E"], 8990: ["E"],
    5526: ["E"], 7581: ["E"], 7631: ["W"], 7643: ["W"], 7644: ["W"], 96076: ["E", "W", "N"],
    97182: ["W"], 97183: ["W"], 7649: ["W", "N"], 7650: ["W", "N"], 7651: ["W", "N"],
    99008: ["W"], 99010: ["W"], 99015: ["W"], 99027: ["N"], 99030: ["N"], 99033: ["N"],
}

EXCLUDE = {
    94969, 95056, 1318, 7462, 4601, 4602, 4603, 4604, 4605, 4606, 78916, 78917, 80324, 80325, 84555, 82081, 82083,
    7604, 7761, 8733, 6201, 2971, 999, 1500, 3366, 2868, 3911, 4299, 5383, 9030, 79961, 84548, 84549, 84550, 84551, 84556, 98830,
    96602, 96603, 96609, 96812,
}

BOSS_WINGS = {
    "SM": {
        "GY": ["Interrogator Vishas", "Bloodmage Thalnos"],
        "LIB": ["Houndmaster Loksey", "Arcanist Doan"],
        "ARM": ["Herod"],
        "CATH": ["High Inquisitor Fairbanks", "Scarlet Commander Mograine", "High Inquisitor Whitemane"],
    },
    "DM": {
        "E": ["Pusillin", "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper", "Isalien"],
        "W": ["Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Tsu'zee", "Immol'thar", "Lord Hel'nurath", "Prince Tortheldrin"],
        "N": ["Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "Cho'Rush the Observer", "King Gordok"],
    },
    "BRS": {
        "L": ["Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mor Grayhoof", "Mother Smolderweb", "Urok Doomhowl", "Quartermaster Zigris", "Halycon", "Gizrul the Slavener", "Overlord Wyrmthalak"],
        "U": ["Pyroguard Emberseer", "Solakar Flamewreath", "Goraluk Anvilcrack", "Warchief Rend Blackhand", "The Beast", "Lord Valthalak", "General Drakkisath"],
    },
    "STRAT": {
        "M": ["Skul", "Ezra Grimm", "Hearthsinger Forresten", "The Unforgiven", "Postmaster Malown", "Timmy the Cruel", "Malor the Zealous", "Cannon Master Willey", "Crimson Hammersmith", "Archivist Galford", "Balnazzar", "Jarien and Sothos"],
        "S": ["Stonespine", "Baroness Anastari", "Black Guard Swordsmith", "Nerub'enkan", "Maleki the Pallid", "Magistrate Barthilas", "Ramstein the Gorger", "Baron Rivendare"],
    },
}

BOSS_ORDER_OVERRIDE = {
    3052: ["Chillhowl", "Elder Tangleclaw", "Khalith the Dreadspinner", "Well of Sorrow", "Amethrax", "Del'lynar Songwood", "Ravus and Darlissa", "Sonya Darkhallow", "Umbrinoth"],
    2981: ["Bandalar, Summit Guardian", "Ancient of Decay", "Time-Lost Battalion", "Sylvestris Dusksong", "Old Gloomlurker", "Gharalis the Abyssal", "Kathris the Haunted", "Anara Chillwind", "Elder Minderel", "Tracker Stillwind", "Council of Thorns", "Nythus the Dreambound", "Valdrus Blackthorne, the Wild King"],
    36: ["Rhahk'Zor", "Miner Johnson", "Sneed", "Gilnid", "Mr. Smite", "Cookie", "Captain Greenskin", "Edwin VanCleef"],
    349: ["Noxxion", "Razorlash", "Lord Vyletongue", "Celebras the Cursed", "Landslide", "Tinkerer Gizlock", "Rotgrip", "Princess Theradras"],
    48: ["Ghamoo-ra", "Lady Sarevess", "Gelihast", "Lorgus Jett", "Baron Aquanis", "Twilight Lord Kelris", "Old Serra'kis", "Aku'mai"],
    90: ["Grubbis", "Viscous Fallout", "Electrocutioner 6000", "Crowd Pummeler 9-60", "Mekgineer Thermaplugg"],
    109: ["Atal'alarion", "Dreamscythe", "Weaver", "Jammal'an the Prophet", "Morphaz", "Hazzas", "Avatar of Hakkar", "Shade of Eranikus"],
    189: None,
    3065: ["Faldrim Anvilmar", "Magmatus", "Plunder", "Durgen Dirgehammer"],
    2999: ["Witherfang", "The Baron", "Viktor the Vile", "The Abandoned", "Bjork", "Rath'mael", "Lordaeron Captain"],
    2970: ["Zul'Alai", "Primeval Elemental", "Var'Taka", "Captain Dreadrise", "Deathless Marrow", "Min'loth the Serpent"],
    3039: ["Slavecrusher Grox", "Twilight Commander Zarmok", "War Handler Ashka", "Nar'gurk", "Bossman Toof", "Overlord Mugg"],
    2959: ["Atrexis the Grave Knight", "Lyn the Ignored", "Mana Devourer", "Arcane Anomaly", "Fel Ancient", "Arcanic Enigma", "Unstable Sentinel", "Shade of the Archmage"],
    2994: ["Tidemistress Ca'zass", "Overseer Wrex", "Katerina the Cleaner", "Blazeroar", "The Questioner"],
    2974: ["Impaan the Imprisoner", "Withermaw", "Bonesnout the Unbroken", "Unbound Spirit", "Elder Shaman Bloodmane", "Blackmaw Behemoth", "Varrox Bleakhoof"],
    3001: ["Cinder", "Titanosaur", "Snowtalon", "Tor'Rel and Izha'Rel", "Vitrix", "Direhorn Matriarch", "Thunderhoof", "Venomridge", "Bolt", "King Op", "Nanaya"],
    289: ["Kirtonos the Herald", "Jandice Barov", "Rattlegore", "Marduk Blackpool", "Vectus", "Ras Frostwhisper", "Kormok", "Instructor Malicia", "Doctor Theolen Krastinov", "Lorekeeper Polkelt", "The Ravenian", "Lord Alexei Barov", "Lady Illucia Barov", "Darkmaster Gandling"],
}

GLAIVE = {"requiredLevel": 60, "questLevel": 60, "requiredRaces": 0, "requiredClasses": 0, "zoneOrSort": 16871}

MANUAL_QUESTS.update({
    97269: dict(GLAIVE, name="The Darkened Glaive", startedBy=[[14368]], finishedBy=[[14368]], objectivesText=["Hold Sonya's Darkened Glaive up so that Lorekeeper Lydros may study it."], sourceItemId=269027),
    96769: dict(GLAIVE, name="The Darkened Glaive", startedBy=[[14368]], finishedBy=[[267097]], preQuestSingle=[97269], objectivesText=["Return to Maerion Thaelemaches and tell him what you've learned."]),
    97272: dict(GLAIVE, name="The Darkened Glaive", startedBy=[[267097]], finishedBy=[[267097]], preQuestSingle=[96769], objectivesText=["Speak to Maerion Thaelemaches and learn what needs to be done."]),
    97273: dict(GLAIVE, name="The Darkened Glaive", startedBy=[[267097]], finishedBy=[[267097]], preQuestSingle=[97272], objectives={"1": [[259913]], "3": [[269027]]},
                objectivesText=["Engage the demon responsible for the corruption of Quel'Shalla and use the weapon against it and its minions during the battle. Once you have absorbed a sufficient amount of demonic energy, destroy the demon."]),
})

PATCH_QUESTS = {
    96265: {"startedBy": {"3": [277154]}, "requiredClasses": 0, "nextQuestInChain": 96266},
    96266: {"requiredClasses": 0, "preQuestSingle": [96265], "requiredMinRep": [2819, 9000]},
    97252: {"startedBy": [[268606]], "finishedBy": [[268606]], "requiredClasses": 0, "requiredRaces": 0, "preQuestSingle": [96266], "zoneOrSort": 16871, "objectivesText": ["Take the finished Brooch of the Wardens from Thera Duskwhisper."]},
    97182: {"finishedBy": [[14566]]},
    97183: {"startedBy": [[14566]], "preQuestSingle": [97182]},
    97185: {"finishedBy": [[14568]]},
    100282: {"questLevel": 60, "preQuestSingle": [97185]},
    98325: {"nextQuestInChain": 4903},
    95250: {"startedBy": [[265701]], "finishedBy": [[265701]]},
    95790: {"startedBy": {"2": [900002]}},
    96379: {"objectives": {"3": [[274041]]}},
}

PATCH_NPCS = {
    1267: {"spawns": {1: [[46.8, 52.4]]}, "zoneID": 1},
    1268: {"spawns": {1: [[45.8, 49.2]]}, "zoneID": 1},
    6181: {"spawns": {1: [[52.6, 36.8]]}, "zoneID": 1},
    16033: {"spawns": {46: [[32.2, 25.4]]}, "zoneID": 46},
    264936: {"spawns": {1: [[64.8, 58.4]]}, "zoneID": 1},
    250077: {"name": "Kathris the Haunted"},
    250079: {"name": "Valdrus Blackthorne, the Wild King"},
    265701: {"zoneID": 16611},
    268044: {"friendlyToFaction": "AH"},
    259912: {"name": "Sonya Darkhallow", "zoneID": 16871, "rank": 3},
    259913: {"name": "Umbrinoth", "zoneID": 16871, "rank": 3},
}

PATCH_NPCS.update({
    259867: {"name": "Chillhowl", "zoneID": 16871, "rank": 3},
    259902: {"name": "Khalith the Dreadspinner", "zoneID": 16871, "rank": 3},
    259904: {"name": "Elder Tangleclaw", "zoneID": 16871, "rank": 3},
    990001: {"name": "Ravus", "zoneID": 16871, "rank": 3},
})

PATCH_OBJECTS = {
    900001: {"name": "Cache of the Wardens", "zoneID": 16871},
    900002: {"name": "Torn Field Journal", "zoneID": 16667},
}

PATCH_ITEMS = {
    269027: {"name": "Sonya's Darkened Glaive", "npcDrops": [259912]},
    277154: {"name": "Corrupted Gemstone"},
    285951: {"npcDrops": [262127]},
    285952: {"npcDrops": [261809]},
    285953: {"objectDrops": [179564]},
    279026: {"npcDrops": [250079]},
    279034: {"npcDrops": [990001]}, 279035: {"npcDrops": [990001]}, 279036: {"npcDrops": [990001]},
    279037: {"objectDrops": [900001]}, 279038: {"objectDrops": [900001]}, 279039: {"objectDrops": [900001]},
}

QUEST_NAMES = {167: "Oh Brother...", 275: "Blisters on the Land", 387: "Quell the Uprising", 4002: "The Eastern Kingdoms"}

ITEM_NAMES = {17762: "Gem of the Second Khan", 17763: "Gem of the Third Khan", 17764: "Gem of the Fourth Khan", 17765: "Gem of the Fifth Khan"}

BUILD = "1.60.1.71619"

NEEDS_ITEM = {
    98969: 279033, 98970: 279031, 98974: 279032,
    98979: 279029, 98981: 279030, 99004: 279028,
    99008: 279034, 99010: 279035, 99015: 279036,
    99019: 279026, 99020: 279024, 99025: 279025, 99027: 279039, 99030: 279038, 99033: 279037,
    99036: 279042, 99039: 279041, 99042: 279040,
    97269: 269027,
}
