#!/bin/sh
# Runs every offline test of the addon against the mock client (Lua 5.1).
# Usage: sh tests/run_all.sh        Exit code 0 = everything passed.
T="$(cd "$(dirname "$0")" && pwd)"
A="$(dirname "$T")"
LUA="${LUA:-lua5.1}"
failed=0

# The tests do not depend on each other: they all run at the same time.
W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT
n=0
run() {
    n=$((n + 1))
    printf '%s\n' "$1" > "$W/$n.name"; shift
    ( "$LUA" "$@" > "$W/$n.out" 2>&1; echo $? > "$W/$n.code" ) &
}

for f in "$A"/*.lua; do
    if command -v luac5.1 >/dev/null 2>&1; then
        luac5.1 -p "$f" || failed=1
    fi
done

for build in vigil shockadin protection retEcho retribution levelling native instance french warrior; do
    run "build $build" "$T/builds.lua" "$T" "$A" "$build"
done
run "Seal, mana, alerts, report" "$T/seal.lua" "$T" "$A"
run "stopping a cast" "$T/interrupt.lua" "$T" "$A"
run "Forbearance" "$T/forbearance.lua" "$T" "$A"
run "before a fight" "$T/prep.lua" "$T" "$A"
run "allies to cleanse" "$T/cleanse.lua" "$T" "$A"
run "auras and blessings in a fight" "$T/fight.lua" "$T" "$A"
run "the same, without lists in a fight" "$T/fight.lua" "$T" "$A" bare
run "change of Seal" "$T/swap.lua" "$T" "$A"
run "aggro" "$T/threat.lua" "$T" "$A"
run "blessings panel" "$T/group.lua" "$T" "$A"
run "trinket to change" "$T/trinkets.lua" "$T" "$A"
run "login in combat" "$T/combatlogin.lua" "$T" "$A"
run "aura fallback" "$T/fallback.lua" "$T" "$A"
run "edit mode, key labels" "$T/edit.lua" "$T" "$A"
run "key labels (game buttons)" "$T/keys.lua" "$T" "$A" buttons
run "key labels (slot numbers)" "$T/keys.lua" "$T" "$A" slots
run "target's cast and aggro, moved" "$T/blocks.lua" "$T" "$A"
run "options window" "$T/options.lua" "$T" "$A"
run "bring any ability into a row" "$T/adding.lua" "$T" "$A"
run "every page, level 1" "$T/pages.lua" "$T" "$A" new
run "every page, Unsealed Wrath in French" "$T/pages.lua" "$T" "$A" retEcho frFR
run "every page, Protection" "$T/pages.lua" "$T" "$A" protection
run "level 1 paladin" "$T/newcomer.lua" "$T" "$A"
run "settings as a text" "$T/share.lua" "$T" "$A"
run "trinkets, detached rows" "$T/rows.lua" "$T" "$A"
run "battleground (entered from the world)" "$T/battleground.lua" "$T" "$A" enter
run "battleground (interface loaded in the match)" "$T/battleground.lua" "$T" "$A" reload

wait
i=0
while [ "$i" -lt "$n" ]; do
    i=$((i + 1))
    if [ "$(cat "$W/$i.code")" = 0 ]; then
        echo "ok    $(cat "$W/$i.name")"
    else
        echo "FAIL  $(cat "$W/$i.name")"
        grep -vE '^ +ok ' "$W/$i.out" | sed 's/^/      /'
        failed=1
    fi
done

if [ "$failed" -eq 0 ]; then echo "All tests passed."; else echo "Some tests FAILED."; fi
exit "$failed"
