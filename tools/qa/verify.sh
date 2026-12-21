#!/usr/bin/env bash
set -eu
# Report every independent failure from a single import. A broken import
# stops immediately. Any other failure still blocks both exports.
failed=()
cd "$(dirname "$0")/../.."
mkdir -p build/qa
# Run against the checkout before the editor can regenerate a missing sidecar.
python3 tools/audio/inventory.py
python3 tools/audio/test_inventory.py
python3 tools/audio/test_production.py
verify() {
  local name="$1" logfile=build/qa/"$1".log
  local limit=${HWH_QA_TIMEOUT:-600} start=$SECONDS rc=0
  if [[ ! "$limit" =~ ^[1-9][0-9]*$ ]]; then
    echo "HWH_QA_TIMEOUT must be a positive number of seconds" >&2
    exit 2
  fi
  # Cold imports include every audio stream, model and physical document.
  # A clean archive on a shared CPU took over ten minutes to import.
  if [[ "$name" == import ]] && (( limit < 1800 )); then limit=1800; fi
  shift
  printf "%-26s" "$name"
  timeout "$limit" "${GODOT:-godot}" --headless --path game "$@" >"$logfile" 2>&1 || rc=$?
  if (( rc )) || grep -Eq 'SCRIPT ERROR:|ERROR:|[Ll]eaked at exit|Missing station sound|No recorded take|Unknown station effect' "$logfile"; then
    echo "FAIL ($((SECONDS-start))s, exit $rc)"
    if (( rc == 124 )); then echo "Timeout after ${limit}s"; fi
    tail -36 "$logfile"
    if [[ "$name" == import ]]; then exit 1; fi
    failed+=("$name")
    return 0
  fi
  echo "PASS ($((SECONDS-start))s)"
}
verify import --import
verify record -s res://tests/record_test.gd
verify restart_matrix -s res://tests/restart_matrix.gd
verify shift_recovery --fixed-fps 60 -s res://tests/save_recovery.gd
verify profile -s res://tests/profile_test.gd
verify personnel --fixed-fps 60 -s ../tools/qa/casebook.gd
verify director -s res://tests/director_test.gd
verify habits -s res://tests/routine_test.gd
verify shift -s res://tests/shift_test.gd
verify smoke -s res://tests/shift_smoke.gd
verify authoring -s res://tests/shift_authoring.gd
verify bus_evidence -s res://tests/bus_evidence.gd
verify warning_windows -s res://tests/shift_afterimage.gd
verify window_memory -s res://tests/window_restore.gd
verify window_host --fixed-fps 60 -s res://tests/window_host.gd
verify integrated -s res://tests/integration.gd
verify working_survey --fixed-fps 60 -s ../tools/look/chart.gd
verify video_cart --fixed-fps 60 -s ../tools/qa/player/monitor.gd
verify video_pad --fixed-fps 60 -s ../tools/qa/player/monitor.gd -- --pad --size=1280x800
verify wired_door -s ../tools/station/threshold_check.gd
verify wired_host -s ../tools/station/threshold_host.gd
verify wired_walk --fixed-fps 60 -s ../tools/station/threshold_play.gd
verify wired_pad --fixed-fps 60 -s ../tools/station/threshold_play.gd -- --pad --size=1280x800
verify video_flat --fixed-fps 60 -s ../tools/qa/player/monitor.gd -- --flat
verify movement --fixed-fps 60 -s ../tools/qa/player/motion.gd
verify desk_slow --fixed-fps 24 --resolution 1920x1080 -s ../tools/desk/input_check.gd -- --pad --size=1920x1080
verify seat --fixed-fps 60 -s ../tools/qa/seat.gd
verify visitor --fixed-fps 60 -s ../tools/qa/visitor.gd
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
verify office_walk --fixed-fps 60 -s ../tools/station/walk.gd
verify office_walk_pad --fixed-fps 60 -s ../tools/station/walk.gd -- --pad --size=1280x800
verify reference --fixed-fps 60 -s ../tools/qa/reference.gd
verify guidance --fixed-fps 60 -s ../tools/qa/guidance.gd
verify first_impression --fixed-fps 60 -s ../tools/qa/first_impression.gd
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
verify fold_contact --fixed-fps 60 -s ../tools/desk/fold_test.gd
verify fold_support -s ../tools/desk/folds.gd -- --check
verify pen_contact --fixed-fps 60 -s ../tools/desk/writing_test.gd
verify kit_keys --fixed-fps 60 -s ../tools/desk/kit_test.gd
verify kit_table --fixed-fps 60 -s ../tools/desk/kit_host.gd
verify kit_stick --fixed-fps 60 -s ../tools/desk/kit_host.gd -- --pad
verify outros --fixed-fps 60 -s ../tools/qa/outros.gd
for script in map/verify map/inspect map/road_test map/desk_test map/field_test map/lens_test map/reach_test duty/test fixtures/test storm/sedan/test storm/test_storm storm/test_relay audio/test_audio audio/test_mix audio/test_encounter audio/test_score desk/test desk/drawer_test desk/receiver_fit desk/telemetry_test desk/hand_test desk/cuff_test desk/press_test desk/dial_test desk/vhf_test desk/cup_test desk/knock_test station/strike station/equipment_check station/breakroom station/tracks station/chair station/watch station/validate station/test_patch station/stencil_save station/archive_access; do
  if [[ -e "tools/$script.gd" ]]; then
    verify "${script//\//_}" -s "../tools/$script.gd"
  fi
done
verify audio_overlap --fixed-fps 60 -s ../tools/audio/test_overlap.gd
verify first_entry --fixed-fps 60 -s ../tools/qa/player/first.gd
verify seated_first --fixed-fps 60 -s ../tools/qa/player/first.gd -- --seated
verify seated_pad --fixed-fps 60 -s ../tools/qa/player/first.gd -- --seated --pad --size=1280x800
verify ridge_advice --fixed-fps 60 -s ../tools/qa/player/first.gd -- --pad --size=1280x800 --ridge-access
verify paper_clearance --fixed-fps 60 -s ../tools/map/paper_prompts.gd
verify free_line --fixed-fps 60 -s ../tools/qa/call_waiting.gd
verify standby_bell --fixed-fps 60 -s ../tools/qa/standby_bell.gd
verify note_layout --fixed-fps 60 -s ../tools/map/typewriter.gd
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
  verify known_route -s ../tools/qa/known_route.gd
  verify full_authoring -s res://tests/campaign_authoring.gd
  verify two_callers -s res://tests/campaign_evidence.gd
  verify testimony --fixed-fps 60 -s res://tests/campaign_evidence_host.gd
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
  if [[ -f tools/qa/player/campaign.gd ]]; then
    verify night_keyboard --fixed-fps 60 -s ../tools/qa/player/campaign.gd -- --size=1280x720
    verify night_pad --fixed-fps 60 -s ../tools/qa/player/campaign.gd -- --pad --size=1280x800
  fi
fi

if (( ${#failed[@]} )); then
  printf 'Failed stages: %s\n' "${failed[*]}" >&2
  exit 1
fi
