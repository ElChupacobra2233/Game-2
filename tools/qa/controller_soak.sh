#!/usr/bin/env bash
# Repeated, isolated input routes on an imported Extended checkout. Keep the
# Godot process boundary so shutdown and startup hit the mixer each time.
set -euo pipefail
cd "${1:-$(dirname "$0")/../..}"
rounds=${2:-6}
[[ $rounds =~ ^[1-9][0-9]*$ && -s game/project.godot && -d game/.godot/imported ]]
test -f game/campaign/campaign.gd
base=${3:-$PWD/build/soak-$(date -u +%Y%m%d-%H%M%S)-$$}
mkdir -p "$base"
base=$(realpath "$base")
export XDG_DATA_HOME=$base/data XDG_CONFIG_HOME=$base/config XDG_CACHE_HOME=$base/cache
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
report() { printf '%s %s\n' "$(date -u +%FT%TZ)" "$*" | tee -a "$base/results.log"; }
report "$("${GODOT:-godot}" --version) run count $rounds"
for ((i=1; i<=rounds; i++)); do
    args=(--branches --verbose --pad --size=1280x800)
    mode=flat
    if (( i % 2 == 0 )); then mode=physical; args+=(--physical); fi
    output="$base/attempt-$i.log"
    report "Starting $i $mode"
    status=0
    "${GODOT:-godot}" --headless --path game --fixed-fps 60 -s ../tools/qa/player/night.gd -- "${args[@]}" >"$output" 2>&1 || status=$?
    if (( status != 0 )) || grep -Eq 'ERROR:|^FAIL |[Ll]eaked at exit|Missing station sound|No recorded take|Unknown station effect' "$output" ||
      ! grep -E '^Input events .* / failures 0$' "$output" >/dev/null; then
        report "Failure $i $mode exit $status"
        tail -n 24 "$output"
        exit 1
    fi
    for id in long_book staffed chorus county_line relief lost_station low_count; do
        if ! grep -Fqx "ok   End at 03:32 with $id" "$output"; then
            report "Missing report $id on $i $mode"
            exit 1
        fi
    done
    report "Passed $i $mode $(tail -n 1 "$output")"
done
