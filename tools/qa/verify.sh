#!/usr/bin/env bash
set -eu
# Report every independent failure from a single import. A broken import
# stops immediately. Any other failure still blocks both exports.
failed=()
names=()
cd "$(dirname "$0")/../.."
mkdir -p build/qa
# Run against the checkout before the editor can regenerate a missing sidecar.
python3 tools/audio/inventory.py
python3 tools/audio/test_inventory.py
python3 tools/audio/test_production.py
python3 tools/qa/samplers.py
# HWH_QA_JOBS runs that many independent stages at once, each with its own
# profile. Stages that measure the mixer or the wall clock run alone afterwards,
# so contention can neither fail them nor hide a fault. One job keeps the
# original order and the shared profile.
jobs=${HWH_QA_JOBS:-1}
limit=${HWH_QA_TIMEOUT:-600}
# These stages play the old nights. More than half of them start the game and use its
# title or its saves, and the title offers the new night by now (host.gd, leads).
# The new night has its own stages in tools/town/qa. HWH_OLD_NIGHTS= shows them its title.
export HWH_OLD_NIGHTS=${HWH_OLD_NIGHTS-1}
for setting in "$jobs" "$limit"; do
  if [[ ! "$setting" =~ ^[1-9][0-9]*$ ]]; then
    echo "HWH_QA_JOBS and HWH_QA_TIMEOUT must be positive numbers" >&2
    exit 2
  fi
done
# Machines can share the table: HWH_QA_PART=2/4 takes every fourth stage from the second on.
part=${HWH_QA_PART:-1/1}
if [[ ! "$part" =~ ^[1-9][0-9]*/[1-9][0-9]*$ ]] || (( ${part%/*} > ${part#*/} )); then
  echo "HWH_QA_PART must look like 2/4" >&2
  exit 2
fi
turn=0
results=$(mktemp -d)
trap 'rm -rf "$results"' EXIT
alone=()

run_stage() {
  local name="$1" logfile=build/qa/"$1".log
  local allowed=$limit start=$SECONDS rc=0 text
  # Cold imports include every audio stream, model and physical document.
  # A clean archive on a shared CPU took over ten minutes to import.
  if [[ "$name" == import ]] && (( allowed < 1800 )); then allowed=1800; fi
  shift
  if (( jobs > 1 )) && [[ "$name" != import ]]; then
    local home="$results/$name.profile"
    mkdir -p "$home/data" "$home/config" "$home/cache"
    export XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache"
  fi
  timeout "$allowed" "${GODOT:-godot}" --headless --path game "$@" >"$logfile" 2>&1 || rc=$?
  printf -v text "%-26s" "$name"
  if (( rc )) || grep -Eq 'SCRIPT ERROR:|ERROR:|[Ll]eaked at exit|Missing station sound|No recorded take|Unknown station effect' "$logfile"; then
    text+="FAIL ($((SECONDS-start))s, exit $rc)"
    if (( rc == 124 )); then text+=$'\n'"Timeout after ${allowed}s"; fi
    # A single write keeps simultaneous failures readable.
    printf '%s\n%s\n' "$text" "$(tail -36 "$logfile")"
  else
    echo "${text}PASS ($((SECONDS-start))s)"
    touch "$results/$name.passed"
  fi
}

verify() {
  local name="$1"
  if [[ "$name" == import ]]; then
    run_stage "$@"
    if [[ ! -e "$results/import.passed" ]]; then exit 1; fi
    return 0
  fi
  turn=$((turn+1))
  if (( (turn-1) % ${part#*/} != ${part%/*}-1 )); then return 0; fi
  names+=("$name")
  if (( jobs == 1 )); then
    run_stage "$@"
    return 0
  fi
  case "$name" in
    playback|dispatch_audio|mixer_lag|warning_gap|visitor_audio|audio_*|title_*|leave_*|deck|clock)
      alone+=("$(printf '%q ' "$@")")
      return 0;;
  esac
  while (( $(jobs -rp | wc -l) >= jobs )); do wait -n || true; done
  ( run_stage "$@" ) &
}
verify import --import
verify record -s res://tests/record_test.gd
verify restart_matrix -s res://tests/restart_matrix.gd
verify shift_recovery --fixed-fps 60 -s res://tests/save_recovery.gd
verify profile -s res://tests/profile_test.gd
verify personnel --fixed-fps 60 -s ../tools/qa/casebook.gd
verify director -s res://tests/director_test.gd
verify habits -s res://tests/routine_test.gd
verify resolution -s res://tests/resolution_test.gd
verify rehearsal -s res://tests/rehearsal_test.gd
verify shift -s res://tests/shift_test.gd
verify smoke -s res://tests/shift_smoke.gd
verify shift_rings -s res://tests/shift_rings.gd
verify names -s res://tests/shift_names.gd
verify held_door -s res://tests/shift_hold.gd
verify authoring -s res://tests/shift_authoring.gd
verify bus_evidence -s res://tests/bus_evidence.gd
verify warning_windows -s res://tests/shift_afterimage.gd
verify window_memory -s res://tests/window_restore.gd
verify window_host --fixed-fps 60 -s res://tests/window_host.gd
verify integrated -s res://tests/integration.gd
verify working_survey --fixed-fps 60 -s ../tools/look/chart.gd
verify photo_pad --fixed-fps 60 -s ../tools/qa/photo_pad.gd
verify video_cart --fixed-fps 60 -s ../tools/qa/player/monitor.gd
verify video_pad --fixed-fps 60 -s ../tools/qa/player/monitor.gd -- --pad --size=1280x800
verify wired_door -s ../tools/station/threshold_check.gd
verify wired_host -s ../tools/station/threshold_host.gd
verify wired_walk --fixed-fps 60 -s ../tools/station/threshold_play.gd
verify wired_pad --fixed-fps 60 -s ../tools/station/threshold_play.gd -- --pad --size=1280x800
verify last_nine --fixed-fps 60 -s ../tools/qa/last_nine.gd
verify sitting_still --fixed-fps 60 -s ../tools/qa/vigil.gd -- the_run touches hold_offs switched_off the_key older stand_in
verify slowed_down --fixed-fps 60 -s ../tools/qa/vigil.gd -- the_room mari nobody in_the_window the_stamp longer_nights
verify empty_desk --fixed-fps 60 -s ../tools/qa/stand_in.gd -- a_long_quiet her_eyes_on_it she_keeps_watch a_whole_shift_of_it out_of_order kept other_chapters
verify work_goes_on --fixed-fps 60 -s ../tools/qa/stand_in.gd -- one_more_call in_the_chair at_work clear_of_calls after_fitch before_and_after
verify idle_short --fixed-fps 60 -s ../tools/qa/idle_nights.gd -- short
verify video_flat --fixed-fps 60 -s ../tools/qa/player/monitor.gd -- --flat
verify movement --fixed-fps 60 -s ../tools/qa/player/motion.gd
verify desk_slow --fixed-fps 24 --resolution 1920x1080 -s ../tools/desk/input_check.gd -- --pad --size=1920x1080
verify seat --fixed-fps 60 -s ../tools/qa/seat.gd
verify visitor --fixed-fps 60 -s ../tools/qa/visitor.gd
verify at_the_glass --fixed-fps 60 -s ../tools/qa/pressed.gd
verify glass_voice --fixed-fps 60 -s ../tools/look/through.gd
verify camera_memory --fixed-fps 60 -s ../tools/qa/player/double.gd
verify camera_memory_pad --fixed-fps 60 -s ../tools/qa/player/double.gd -- --flat --pad --size=1280x800
verify camera_ordinary --fixed-fps 60 -s ../tools/qa/player/double.gd -- --ivory
verify camera_pencil --fixed-fps 60 -s ../tools/qa/player/double.gd -- --pencil --pad --size=1280x800
verify camera_reach --fixed-fps 60 -s ../tools/qa/borrowed.gd
verify video_loss --fixed-fps 60 -s ../tools/storm/test_loss.gd
verify ridge_traffic -s ../tools/storm/ridge_test.gd
verify field_trip --fixed-fps 60 -s ../tools/station/room_test.gd
verify shadow_sweep --fixed-fps 60 -s ../tools/storm/test_cart.gd
verify playback --max-fps 30 -s ../tools/audio/test_playback.gd
verify dispatch_audio --max-fps 60 -s ../tools/audio/test_dispatch.gd
verify mixer_lag --max-fps 30 -s ../tools/audio/test_playback.gd -- --slow-output
verify warning_gap --max-fps 30 -s ../tools/audio/test_mix.gd -- --slow-warning
verify visitor_audio --max-fps 60 -s ../tools/audio/test_visitor.gd -- --stagger
verify chair_body --fixed-fps 60 -s ../tools/station/seat_camera.gd
verify torch --fixed-fps 60 -s ../tools/station/torch_check.gd
verify office_walk --fixed-fps 60 -s ../tools/station/walk.gd
verify office_walk_pad --fixed-fps 60 -s ../tools/station/walk.gd -- --pad --size=1280x800
verify reference --fixed-fps 60 -s ../tools/qa/reference.gd
verify held_keys --fixed-fps 60 -s ../tools/qa/held_keys.gd
verify afterhours --fixed-fps 60 -s ../tools/qa/afterhours.gd
verify afterhours_title --fixed-fps 60 -s ../tools/qa/afterhours.gd -- --from-title
verify off_desk --fixed-fps 60 -s ../tools/qa/off_desk.gd
verify leave_pause --max-fps 60 -s ../tools/qa/leave.gd -- pause
verify leave_title --max-fps 60 -s ../tools/qa/leave.gd -- title
verify leave_close --max-fps 60 -s ../tools/qa/leave.gd -- close
verify leave_stuck --max-fps 60 -s ../tools/qa/leave.gd -- stuck
verify last_decision --fixed-fps 60 -s ../tools/qa/last_decision.gd
verify guidance --fixed-fps 60 -s ../tools/qa/guidance.gd
verify first_impression --fixed-fps 60 -s ../tools/qa/first_impression.gd
verify title_place --fixed-fps 60 -s ../tools/qa/front.gd
verify preferences --fixed-fps 60 -s ../tools/qa/options.gd
verify equipment --fixed-fps 60 -s ../tools/qa/equipment.gd
verify terminal --fixed-fps 60 -s ../tools/qa/terminal.gd
verify timecard --fixed-fps 60 -s ../tools/qa/claim_host.gd
verify time_clock --fixed-fps 60 -s ../tools/station/payroll.gd
verify contact --fixed-fps 60 -s ../tools/qa/entry_contact.gd
verify passing_cruiser -s ../tools/qa/patrol.gd
verify line_echo --fixed-fps 60 -s ../tools/qa/pair.gd
verify handset_echo --fixed-fps 60 -s ../tools/desk/echo_test.gd
verify cable_contact --fixed-fps 60 -s ../tools/desk/bell_test.gd
verify winding --fixed-fps 60 -s ../tools/desk/winding_test.gd
verify dial_reach --fixed-fps 60 -s ../tools/desk/dial_reach.gd
verify fold_contact --fixed-fps 60 -s ../tools/desk/fold_test.gd
verify fold_support -s ../tools/desk/folds.gd -- --check
verify pen_contact --fixed-fps 60 -s ../tools/desk/writing_test.gd
verify kit_keys --fixed-fps 60 -s ../tools/desk/kit_test.gd
verify kit_table --fixed-fps 60 -s ../tools/desk/kit_host.gd
verify kit_stick --fixed-fps 60 -s ../tools/desk/kit_host.gd -- --pad
verify sign_off --fixed-fps 60 -s ../tools/qa/sign_off.gd
verify outros --fixed-fps 60 -s ../tools/qa/outros.gd
for script in map/verify map/inspect map/road_test map/desk_test map/field_test map/lens_test map/reach_test map/aim duty/test fixtures/test storm/sedan/test storm/test_storm storm/test_relay storm/focus audio/test_audio audio/test_mix audio/test_encounter audio/test_score desk/test desk/drawer_test desk/receiver_fit desk/telemetry_test desk/hand_test desk/cuff_test desk/press_test desk/dial_test desk/vhf_test desk/cup_test desk/knock_test station/strike station/equipment_check station/breakroom station/tracks station/chair station/watch station/validate station/test_patch station/stencil_save station/archive_access; do
  if [[ -e "tools/$script.gd" ]]; then
    verify "${script//\//_}" -s "../tools/$script.gd"
  fi
done
verify audio_overlap --fixed-fps 60 -s ../tools/audio/test_overlap.gd
verify downspout -s ../tools/audio/test_downspout.gd
verify first_entry --fixed-fps 60 -s ../tools/qa/player/first.gd
verify seated_first --fixed-fps 60 -s ../tools/qa/player/first.gd -- --seated
verify seated_pad --fixed-fps 60 -s ../tools/qa/player/first.gd -- --seated --pad --size=1280x800
verify ridge_advice --fixed-fps 60 -s ../tools/qa/player/first.gd -- --pad --size=1280x800 --ridge-access
verify paper_clearance --fixed-fps 60 -s ../tools/map/paper_prompts.gd
verify free_line --fixed-fps 60 -s ../tools/qa/call_waiting.gd
verify standby_bell --fixed-fps 60 -s ../tools/qa/standby_bell.gd
verify ring_back --fixed-fps 60 -s ../tools/qa/ring_back.gd
verify open_line --fixed-fps 60 -s ../tools/qa/stay.gd -- ridge hands_on notices
verify open_line_away --fixed-fps 60 -s ../tools/qa/stay.gd -- called_away the_tape
verify open_line_stop --fixed-fps 60 -s ../tools/qa/stay.gd -- the_stop
verify open_line_stamp --fixed-fps 60 -s ../tools/qa/stay.gd -- midnight dry red_rings_on at_the_panel
verify open_line_low --fixed-fps 60 -s ../tools/qa/stay.gd -- low_road the_report
verify open_line_room --fixed-fps 60 -s ../tools/qa/stay.gd -- the_log the_room
verify open_line_files --fixed-fps 60 -s ../tools/qa/stay.gd -- files
verify open_line_rates --fixed-fps 60 -s ../tools/qa/stay.gd -- rates_30 rates_60
verify open_line_fast --fixed-fps 60 -s ../tools/qa/stay.gd -- rates_144
verify open_line_keys --fixed-fps 60 -s ../tools/qa/player/open_line.gd
verify open_line_pad --fixed-fps 60 -s ../tools/qa/player/open_line.gd -- --pad --size=1280x800
verify names_host --fixed-fps 60 -s ../tools/qa/names.gd -- unseen_hand between_two_sheets a_line in_one_go a_new_row large_and_plain
verify names_ring --fixed-fps 60 -s ../tools/qa/names.gd -- one_ring long_shift
verify note_layout --fixed-fps 60 -s ../tools/map/typewriter.gd
verify note_keys --fixed-fps 60 -s ../tools/qa/player/notebook.gd -- --size=1280x720
verify note_stick --fixed-fps 60 -s ../tools/qa/player/notes_pad.gd -- --pad --size=1280x720
verify plate_pad --fixed-fps 60 -s ../tools/qa/player/entry.gd -- --pad --size=1280x800
verify switch_inputs --fixed-fps 60 -s ../tools/qa/player/change_device.gd
verify handset_turn --fixed-fps 60 -s ../tools/desk/turning.gd
verify other_dispatcher --fixed-fps 60 -s ../tools/station/cam03.gd
verify tuning_contact --fixed-fps 60 -s ../tools/desk/radio_reach_test.gd
verify tuning_keys --fixed-fps 60 -s ../tools/qa/player/detent.gd -- --size=1280x720
verify tuning_pad --fixed-fps 60 -s ../tools/qa/player/detent.gd -- --pad --size=1280x800
verify dial_keys --fixed-fps 60 -s ../tools/qa/player/keypad.gd -- --size=1280x720
verify dial_stick --fixed-fps 60 -s ../tools/qa/player/keypad.gd -- --pad --size=1280x800
verify reach_switch --fixed-fps 60 -s ../tools/qa/player/receiver.gd
verify reach_switch_pad --fixed-fps 60 -s ../tools/qa/player/receiver.gd -- --pad --size=1280x800
verify reach_switch_flat --fixed-fps 60 -s ../tools/qa/player/receiver.gd -- --flat
verify red_cord --fixed-fps 60 -s ../tools/qa/player/held.gd
verify red_cord_pad --fixed-fps 60 -s ../tools/qa/player/held.gd -- --pad --size=1280x800
verify pause_return --fixed-fps 60 -s ../tools/qa/player/navigation.gd -- --pad --size=1280x720
verify desk_sheet --fixed-fps 60 -s ../tools/qa/player/field.gd -- --size=1280x720
verify map_caption --fixed-fps 60 -s ../tools/qa/player/field.gd -- --art --forecast --size=1280x720
verify live_fold --fixed-fps 60 -s ../tools/qa/player/field.gd -- --live --size=1280x720
verify live_stick --fixed-fps 60 -s ../tools/qa/player/field.gd -- --live --pad --size=1280x800
verify live_text --fixed-fps 60 -s ../tools/qa/player/field.gd -- --live --flat --size=1280x720
verify desk_pins --fixed-fps 60 -s ../tools/qa/player/field.gd -- --pad --size=1280x800
verify bus_drag --fixed-fps 60 -s ../tools/qa/player/minibus.gd -- --size=1280x720
verify bus_pad --fixed-fps 60 -s ../tools/qa/player/minibus.gd -- --pad --size=1280x800
verify road_sheet --fixed-fps 60 -s ../tools/qa/player/roads.gd -- --size=1280x720
verify road_overlay --fixed-fps 60 -s ../tools/qa/player/roads.gd -- --pad --size=1280x800
if [[ -f tools/qa/player/play.gd ]]; then
  verify player_keyboard --fixed-fps 60 -s ../tools/qa/player/play.gd -- --size=1280x720
  verify player_pad --fixed-fps 60 -s ../tools/qa/player/play.gd -- --pad --size=1280x800
fi
if [[ -f game/campaign/campaign.gd && -f game/storm/relay.gd ]]; then
  for mode in skip ready immediate refused dispose quit demo; do
    verify "title_${mode}" -s ../tools/qa/loading_campaign.gd -- "$mode"
  done
  verify desk_handheld --fixed-fps 40 --resolution 1280x800 -s ../tools/desk/input_check.gd -- --pad --size=1280x800 --extended
  verify full_shift -s res://tests/campaign_smoke.gd
  verify first_calls -s res://tests/campaign_opening.gd
  verify full_cases -s res://tests/campaign_test.gd
  verify quiet_rescues -s res://tests/campaign_rings.gd
  verify open_lines --fixed-fps 60 -s ../tools/qa/stay_county.gd -- yard trail ice
  verify open_lines_high --fixed-fps 60 -s ../tools/qa/stay_county.gd -- high spur booth
  verify open_lines_late --fixed-fps 60 -s ../tools/qa/stay_county.gd -- rescue slope
  verify open_lines_last --fixed-fps 60 -s ../tools/qa/stay_county.gd -- walk last_run chapter_one
  verify open_lines_left --fixed-fps 60 -s ../tools/qa/stay_county.gd -- nobody bell rung_up window on_file
  verify open_lines_files --fixed-fps 60 -s ../tools/qa/stay_county.gd -- files
  verify other_line --fixed-fps 60 -s ../tools/qa/stay_county.gd -- other
  verify all_names -s res://tests/campaign_names.gd
  verify known_route -s ../tools/qa/known_route.gd
  verify full_authoring -s res://tests/campaign_authoring.gd
  verify two_callers -s res://tests/campaign_evidence.gd
  verify testimony --fixed-fps 60 -s res://tests/campaign_evidence_host.gd
  verify note_links --fixed-fps 60 -s ../tools/qa/player/notebook.gd -- --extended --pad --size=1024x768
  verify note_transfer --fixed-fps 60 -s ../tools/qa/player/notes_pad.gd -- --pad --extended --size=1280x800
  verify acoustic_stamp -s res://tests/campaign_afterimage.gd
  verify acoustic_return --fixed-fps 60 -s res://tests/campaign_afterimage_host.gd
  verify handover_paths --fixed-fps 60 -s res://tests/campaign_handover.gd
  verify pressure -s res://tests/campaign_pressure.gd
  verify full_fairness -s res://tests/campaign_fairness.gd
  verify last_departures -s res://tests/campaign_deadlines.gd
  verify claims -s res://tests/campaign_claim.gd
  verify lamp_test -s res://tests/campaign_lamp.gd
  verify tower_carrier --fixed-fps 60 -s ../tools/station/test_carrier.gd
  verify receipts --fixed-fps 60 -s res://tests/campaign_ticket.gd
  verify full_replay -s res://tests/campaign_replay.gd
  verify documents --fixed-fps 60 -s ../tools/qa/files.gd
  verify deck --fixed-fps 60 -s ../tools/desk/dub_test.gd
  verify cassette --fixed-fps 60 -s ../tools/qa/dub.gd
  verify clock --fixed-fps 60 -s ../tools/qa/campaign_clock.gd -- --rehearsal
  verify night -s ../tools/qa/night.gd
  verify night_choices -s ../tools/qa/optional_clock.gd -- --rehearsal
  verify night_window -s ../tools/qa/optional_clock.gd -- --encounters
  verify idle_early --fixed-fps 60 -s ../tools/qa/idle_nights.gd -- early
  verify idle_late --fixed-fps 60 -s ../tools/qa/idle_nights.gd -- late
  if [[ -f tools/qa/player/campaign.gd ]]; then
    verify night_keyboard --fixed-fps 60 -s ../tools/qa/player/campaign.gd -- --size=1280x720
    verify night_pad --fixed-fps 60 -s ../tools/qa/player/campaign.gd -- --pad --size=1280x800
  fi
fi

wait
for stage in "${alone[@]}"; do
  eval "( run_stage $stage )"
done
for name in "${names[@]}"; do
  if [[ ! -e "$results/$name.passed" ]]; then failed+=("$name"); fi
done
if [[ "$part" == 1/1 ]]; then share=""; else share=" (part $part of $turn)"; fi
echo "Stages passed: $(( ${#names[@]} - ${#failed[@]} )) of ${#names[@]}$share, plus import"
if (( ${#failed[@]} )); then
  printf 'Failed stages: %s\n' "${failed[*]}" >&2
  exit 1
fi
