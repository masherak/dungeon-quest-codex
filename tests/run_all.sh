#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
addon="${1:-DungeonQuestCodex}"
lua=cache/bin/lua
luac=cache/bin/luac
[ -x "$lua" ] || lua=$(command -v lua5.1 || command -v lua)
[ -x "$luac" ] || luac=$(command -v luac5.1 || command -v luac)
if [ -z "$lua" ] || [ -z "$luac" ] || [ ! -f cache/apidata.lua ]; then
    echo "Lua 5.1 or cache/apidata.lua is missing, see the README"
    exit 1
fi
while IFS= read -r file; do
    "$luac" -p "$file" || exit 1
done < <(find "$addon" -name "*.lua")
if grep -rnE '^[[:space:]]*--' "$addon" --include='*.lua'; then
    echo "comments found"
    exit 1
fi
out=$(mktemp -d)
"$lua" tests/harness.lua "$addon" cache > "$out/enUS" 2>&1 &
DQC_LANG=csCZ "$lua" tests/harness.lua "$addon" cache > "$out/csCZ" 2>&1 &
DQC_LANG=csCZ DQC_WOWFCZ=1 "$lua" tests/harness.lua "$addon" cache > "$out/csCZ_WowfCZ" 2>&1 &
DQC_WOWFCZ=1 "$lua" tests/harness.lua "$addon" cache > "$out/enUS_WowfCZ" 2>&1 &
DQC_NO_MEDIA=1 "$lua" tests/harness.lua "$addon" cache > "$out/no_media" 2>&1 &
wait
bad=0
for file in "$out"/*; do
    if grep -q '^problems: 0$' "$file" && grep -q '^errors: 0$' "$file"; then
        echo "$(basename "$file"): ok"
    else
        bad=1
        echo "$(basename "$file"): FAILED"
        grep -E '^problems:|^errors:|^   \[' "$file" | cut -c1-200 | head -20
        tail -3 "$file" | cut -c1-200
    fi
done
rm -rf "$out"
exit $bad
