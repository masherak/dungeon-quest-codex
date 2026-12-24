import os
import shutil
import sys

SOURCE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "DungeonQuestCodex")

CAPTURE = """

local SHOT_SCALE = 1.9
local steps = {
    { "BRD" },
    { "BRD", 4241 },
    { "BRD", 4123 },
    { "BMH", 92066 },
    { "BD" },
    { "HS" },
    { "BRD", 4123, search = "heart" },
    { "DME", map = 429 },
}

local function report(text)
    print("shots: " .. text)
end

local function backdrop()
    local frame = DQCBackdrop or CreateFrame("Frame", "DQCBackdrop", UIParent)
    frame:SetAllPoints()
    frame:SetFrameStrata("BACKGROUND")
    if not frame.fill then
        frame.fill = frame:CreateTexture()
        frame.fill:SetAllPoints()
        frame.fill:SetColorTexture(0.06, 0.045, 0.035, 1)
    end
    frame:Show()
end

local function pose(step)
    DQC_TEST_MAP = step.map
    ns.currentDungeon = step.map and ns.dungeonsByMap[step.map][1] or nil
    local search = ns.DungeonList.search
    if search then
        search:SetText(step.search or "")
        search:ClearFocus()
    end
    ns:Open(step[1], step[2])
    if not step[2] then
        ns:SelectQuest(nil)
    end
    ns:RefreshUI(false)
    ns.DungeonList:ScrollTo(step[1])
    if step[2] then
        ns.QuestList:ScrollTo(step[2])
    end
    local frame = DungeonQuestCodexFrame
    frame:SetScale(SHOT_SCALE)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

function DQC_SHOTS(first, last)
    local format = C_CVar.GetCVar("screenshotFormat")
    C_CVar.SetCVar("screenshotFormat", "png")
    if ActionStatus then
        ActionStatus:SetAlpha(0)
    end
    ns.db.language = "enUS"
    ns:ApplyLanguage()
    ns:Open("BRD")
    backdrop()
    local index = (first or 1) - 1
    local function advance()
        index = index + 1
        local step = steps[index]
        if not step or index > (last or #steps) then
            C_CVar.SetCVar("screenshotFormat", format)
            DQC_TEST_MAP = nil
            ns.currentDungeon = nil
            if ns.DungeonList.search then
                ns.DungeonList.search:SetText("")
            end
            DungeonQuestCodexFrame:Hide()
            DQCBackdrop:Hide()
            report("finished")
            return
        end
        pose(step)
        C_Timer.After(1.2, function()
            Screenshot()
        end)
        C_Timer.After(3.2, advance)
    end
    advance()
end
"""


def swap(path, pairs):
    text = open(path, encoding="utf-8").read()
    for old, new in pairs:
        if text.count(old) != 1:
            raise SystemExit("%s: %d times %r" % (path, text.count(old), old[:60]))
        text = text.replace(old, new)
    open(path, "w", encoding="utf-8").write(text)


def main():
    target = sys.argv[1]
    if os.path.exists(target):
        shutil.rmtree(target)
    shutil.copytree(SOURCE, target, ignore=shutil.ignore_patterns(".*"))
    swap(os.path.join(target, "Core/State.lua"), [
        ("function ns:CurrentDungeons()\n", "function ns:CurrentDungeons()\n    if DQC_TEST_MAP then\n        return ns.dungeonsByMap[DQC_TEST_MAP], DQC_TEST_MAP\n    end\n"),
        ("local refreshPending = false\n", "function DQC_TEST(map)\n    DQC_TEST_MAP = map\n    lastAnnouncedMap = nil\n    announce()\nend\n\nlocal refreshPending = false\n"),
    ])
    with open(os.path.join(target, "UI/Options.lua"), "a", encoding="utf-8") as handle:
        handle.write(CAPTURE)
    print("ready:", target)


main()
