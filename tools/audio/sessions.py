"""Write private actor sheets with dialogue context, decisions and take names.

Run from the project root with a destination outside game/. A full script
requires --campaign. The coda and opening are always included. No actor files
are read unless a directory is supplied explicitly through --performances.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
from pathlib import Path

from actors import ROOT, SCRIPT, CAMPAIGN, CODA, SR, MANIFEST, LONG_MANIFEST, CODA_MANIFEST, route
from inventory import digest


# Explain alternate recordings in story terms on the private performer sheets.
REVISIONS = {
    "c2_camp_south": "The dispatcher sent the water south through Fir Bend.",
    "c4_gravel_brother": "Sol stayed by the phone to talk to his sister.",
    "c5_self_cold": "The dispatcher kept the bolt shut and never looked through the glass.",
    "c5_self_opened": "The dispatcher let you into the office.",
    "c6_warning_old": "The dispatcher gave the old exchange control of the tower.",
    "c6_last_stay": "The dispatcher will stay behind to keep the calls on tape.",
    "c6_last_shared": "The names survived and the old exchange carried the warning.",
}

ENDINGS = {
    "long_book": "Six men from Fir Bend have signed the inquest page.",
    "staffed": "Kit calls your family and hears you answer.",
    "chorus": "For the first time, you can call someone who used to live here.",
    "county_line": "The buses have left. A carbon copy of the book survives.",
    "relief": "You have taken over the dispatcher's seat.",
    "low_count": "The county report leaves people out.",
    "lost_station": "A driver on a road lost in 1965 needs directions to dispatch.",
}

# The two sides can be played independently in the game. On the recording
# sheet, keep each caller beside the supervisor's reply.
CASSETTE = tuple(f"c3_dub_{side}{n}" for n in (1, 2, 3) for side in ("line", "desk"))


def context():
    """Translate choices into useful context for an actor reading alternate lines."""
    cases = json.loads((CAMPAIGN.parent / "cases.json").read_text())
    scenes = {
        "c2_before_4820": ("Before the handover", "The dispatcher calls the dam early."),
        "c2_before_0037": ("Before midnight", "The dispatcher dials the test line early."),
        "c2_transfer_loss": ("Chapter 2 handover", "Tess did not make it out."),
        "c2_deliver": ("Packing spur", "The dispatcher asks you to tell Sol his family is safe."),
        "c4_gravel_word": ("Orchard steps", "The crew has reached high ground. Dispatch relays news from Sol’s sister."),
        "c2_followup": ("After Sol stayed by the phone", "The dispatcher calls you back."),
        "c2_hold": ("Radio dispatch", "The requested unit is busy."),
        "c2_weather": ("Weather broadcast", "The upper transmitter is working."),
        "c2_wrong_time": ("Board two", "The dispatcher used the example time."),
        "c3_help": ("Outside crew", "The dispatcher asks about your work in 1965."),
        "c2_idle_1557": ("Radio check", "Patrol is available."),
        "c2_idle_1543": ("Radio check", "Fire Two is available."),
        "c2_idle_1543_loss": ("Radio check", "Tess is gone. Relay calls for Fire Two."),
        "c4_ident_voices": ("Two calls at the Grange", "The dispatcher asks to compare both girls before connecting the recorder."),
        "c6_end_unattended": ("Six names recovered", "The dispatcher made preparations but left the last call unanswered."),
        "c6_readback": ("Six names recovered", "You choose to read a name back to Ruth."),
        "c4_live_grange": ("While Maris listens to Wren", "The dispatcher dials 5036 with the Grange recording on tape."),
        "c4_wait_register": ("While Maris listens to Wren", "The dispatcher asks how to certify the register without ending the recording."),
        "c6_live_hold": ("While the siren is on the relief line", "The dispatcher dials 5036 before the warning ends."),
    }
    for chapter in range(2, 7):
        scenes[f"c{chapter}_transfer"] = (f"Chapter {chapter} handover", "Brief the dispatcher.")
    for outcome, situation in ENDINGS.items():
        scenes["c6_end_" + outcome] = (situation, "Last call at daybreak")
    for i, scene in enumerate(CASSETTE):
        side = "Caller" if i % 2 == 0 else "Supervisor"
        scenes[scene] = ("Fir Bend, 1965", f"{side} on call {i//2 + 1}")
    labels = {case["id"]: case["label"].title() for case in cases}
    for case in cases:
        for label, moment in (("danger", "Original call from nine minutes ahead"),
                              ("safe", "Revised recording after a rescue"),
                              ("report", "Rescue reported at the deadline"),
                              ("loss", "Deadline passed without a rescue")):
            if case.get(label):
                scenes[case[label]] = (case["goal"], moment)
        for number, scene in case.get("calls", {}).items():
            scenes[scene] = (case["goal"], "The dispatcher dials " + number)
        requests, confirmed = {}, {}
        for choice in case.get("choices", []):
            if choice.get("voice"):
                requests.setdefault(choice["voice"], []).append(choice["label"])
            if choice.get("confirmed_voice"):
                confirmed.setdefault(choice["confirmed_voice"], []).append(choice["label"])
        for scene, prompts in requests.items():
            scenes[scene] = (case["goal"], " or ".join(prompts))
        for scene, prompts in confirmed.items():
            scenes[scene] = (case["goal"], "Already confirmed • " + " or ".join(prompts))
        for variant in case.get("versions", []):
            scene = variant["scene"]
            scenes[scene] = (case["goal"], REVISIONS.get(scene, "Revised recording"))
    for name in ("callbacks", "checkins"):
        path = CAMPAIGN.parent / (name + ".json")
        if not path.exists():
            continue
        for call in json.loads(path.read_text()):
            for branch in call["variants"]:
                if name == "callbacks":
                    elapsed = (23 * 3600 + 47 * 60 + call["at"]) % 86400
                    hour, rest = divmod(elapsed, 3600)
                    minute, second = divmod(rest, 60)
                    situation = f"Calling back at {hour:02d}:{minute:02d}:{second:02d}"
                    prompt = "You reach dispatch on line " + branch["number"]
                else:
                    previous = labels.get(call["after"], "opening")
                    situation = "After the " + previous + " call"
                    prompt = call["label"]
                scenes[branch["scene"]] = (situation, prompt)
    return scenes


DIRECTION = {
    "handover": "Tired. Speak as if the next dispatcher knows the job already.",
    "cal_early": "The children are still boarding. The boy is close enough to hear what you say about his rabbit.",
    "bus_river": "Speak over the water. Hope of rescue gives way to instructions for your daughter.",
    "bus_present": "The children are all accounted for. Wipe mustard off the steering wheel as you answer.",
    "bus_clue": "Give the familiar route without thinking. Only at the end does it occur to you to ask why.",
    "cross_cider": "You recognize Cider. Wait to hear whether you should turn the bus uphill.",
    "bus_warn": "You have the answer. Say Cider back to dispatch as you start the turn. Save your breath for the warning about the climb.",
    "cross_quarry": "Correct the dispatcher gently. You can still see the tracks.",
    "cross_ridge": "The dispatcher has the wrong road. Offer the nearest landmark.",
    "bus_saved": "Count nine in the mirror. Let the second count out on your breath. Wait a beat before the thank-you.",
    "bus_confirm": "Report the wreckage to dispatch. Finish by thanking the person who kept your bus off the bridge.",
    "cal_ridge": "Listen for why dispatch is calling back. You still have to watch the road.",
    "cal_aftermath": "An ordinary return call. Smile at the rabbit. Give August a moment to land.",
    "bus_lost": "Ask for lights quickly. After the order, take a moment to recognize the yellow roof.",
    "medic_blocked": "The patient is slipping away. Keep the message brief enough to help.",
    "ridge_access": "Your father made you pull your elbow in with both windows closed. Smile at the memory. Keep no stretcher clear.",
    "relay_guide": "Keep the crew away from the fallen wire. Make sure they check the photo.",
    "relay_police_detour": "Leave the patrol car behind. Give a clear estimate for the walk.",
    "relay_fire_detour": "Work out how long the mill route will take. Count every minute.",
    "relay_detour_late": "The crew will be too late. Get the breaker cut now.",
    "c2_grange_danger": "Look back at the kitchen. Leave the line for a moment to call Cecil.",
    "c2_check_ora_2": "You want the dispatcher to stay on the phone a little longer. Ask as if it is a small favor.",
    "c2_spur_danger": "Call the truck in to dispatch. When you see Hugo, shout across the loading yard.",
    "c2_wren_danger": "Try to explain how your daughter talks. Let your breath out when you remember where you left her.",
    "c3_dub_line1": "Give your name clearly. You need to know whether the bus could get out.",
    "c3_dub_desk1": "Check the caller's location against your list of empty cabins.",
    "c3_dub_line2": "Start quickly. Slow down when you tell her about the dog.",
    "c3_dub_desk2": "You hear the dog too. Keep moving down the list.",
    "c3_dub_line3": "Leave her time to write down your name. Ask for the time as a favor.",
    "c3_dub_desk3": "Give Glen the time. Turn away from the receiver to speak to Ruth.",
    "c4_gravel_word": "Answer dispatch close to the receiver. Turn to call Sol across the steps. Come back to the phone with his question.",
    "c4_ident_danger": "You thought the song would settle it. Ask for help choosing a door. Get quieter as you hear yourself ask.",
    "c4_ident_test": "Take the pencil from the box. Get dispatch to listen with you before you try the doors.",
    "c4_ident_wait": "Keep your mouth close to the receiver. Leave the other hand on the bolt.",
    "c4_return_danger": "You hear your own voice on an order you never gave. Face Dean, then turn to the handset to ask which order was sent.",
    "c4_return_slicker": "Use exactly June’s voice. Check that dispatch can hear you. Keep the raincoat incidental.",
    "c4_return_yellow": "Recognize your own voice before you try to explain it to anyone else.",
    "c6_end_long_book": "Let yourself ask for help. You have written his name down so many times. Wait for the dispatcher to read it back.",
    "c4_check_lenora_0": "They will share breakfast after nine years. Let that be enough. Pass the offer of Dad’s van on to dispatch.",
    "c6_roll_pikes": "Give Dean’s count of four. Take the man at the foot of the hill yourself. The family is working again.",
    "c6_end_unattended": "Give them the benefit of the doubt. Wait for the scratch of a pencil. Ask again more quietly.",
    "c6_readback": "Say toh-MAHS REE-ohs. Read off the top sheet, then lift it to check the carbon.",
    "c4_badge_confirm": "The evidence is in. Turn from dispatch to Quinn. Slow down as you promise to go find him.",
    "c4_register_signed": "The test came through. You have signed already. Look down at your handwriting before mentioning the F.",
    "c4_live_grange": "You can hear Maris working out which voice belongs to her daughter. Give her until two sixteen.",
    "c4_wait_register": "Let Exhibit C stand alone. Wait until two sixteen to give the old exchange the tape.",
    "c5_lights_danger": "Name the office like an ordinary report. Rush to the main switch warning. Lift on feeds. Release the T of shunt before too.",
    "c5_lights_loss": "Wait for the radio to open. Give Pat’s wife a moment. Remember how close you were to him.",
    "c5_sign_0": "The boy with the rabbit asked about dispatch earlier. Retell it as a small favor, then check that Bellwether was the right name.",
    "c6_live_hold": "Keep the cord in through 03:25:45. Give the time clearly, then reassure the dispatcher that there is time for both calls.",
    "c6_slope_danger": "Count the lights from up high. Speak over the spillway. Give South time to register before asking for mercy.",
    "c6_end_staffed": "A person needs help. Welcome them to Bellwether. Give them time to put their location into words.",
    "c6_end_chorus": "Wait for an answer to Hello. Let the rain fill a little space before the words where you are.",
    "relay_shock": "Warn dispatch about the live feed before the water reaches the cabinet.",
    "relay_grief": "Make the report despite what you have just seen.",
    "self": "Extremely close. Spend as little air as possible.",
    "c5_self_cold": "Kit always warms the cup. Waiting outside the door, you are tired enough to start sounding like him.",
    "window_warning": "Keep your voice low enough that the person outside cannot hear. Take a small breath between sentences.",
    "behind": "Speak through a closed door. Cover the mouthpiece. At 2.45 seconds, finish softly at the listener's ear.",
    "coda_vega": "The good news lands first. Then recognize the person in the lot.",
    "coda_ora": "Keep your voice steady until you get to the word chairs. Leave a moment before sliding apart.",
    "coda_present": "Answer a roll call almost under your breath.",
    "coda_old": "You have taken this exact call before. Be kind.",
}


# The same word can be a question, a report or a reassurance in a single call.
# Keep the action beside the exact line when the actor reads a partial sheet.
TAKE_DIRECTION = {
    "handover_0": "The warm cup is a small favor for the next shift. Let a little pride slip through.",
    "handover_3": "Say VAY-guh. Keep one fifty-five point seven together. Glance at the map before suggesting a pin.",
    "handover_4": "Remember which phone they need after you mention the directory. Let beige phone stand alone.",
    "handover_6": "You remember one last thing just as you reach to stop the tape. Leave a beat after Oh.",
    "weather_1": "Read the bridge closure and the instruction to report obstructions separately. The next bulletin is at one.",
    "checkin_0": "Acknowledge the dispatcher. Picture the roof bending over the gym. The first syllable of bowing rhymes with low.",
    "checkin_1": "Let the dispatcher hear the L in Cal’s and both numbers. Lower your voice when you admit there are only chairs.",
    "motel_1": "Catch yourself. It was a suite. Remember who sleeps there and offer the other rooms.",
    "cal_early_0": "Give the unit number first. Pause after “asking” to check that you understood the boy.",
    "bus_river_1": "Turn to the windshield. You see how much of the bridge has gone. Keep the last vowel in river.",
    "bus_river_3": "Try the door while calling dispatch. Make the T in can’t audible. Leave the last 1.78 seconds to the latch.",
    "bus_river_6": "Find your daughter in the noise. Wait for her to look up. Repeat the last instruction more gently.",
    "bus_present_0": "Answer with your surname. Wipe the rim after “mustard.” Finish the thought turned slightly away.",
    "bus_saved_0": "You catch the falling bridge in your mirror. Work out where you would have been.",
    "medic_saved_1": "Pause after confirm. Look at the patient before you offer to put him on the line.",
    "bus_saved_2": "Glance at the lights behind the bus. You are looking for a place to pull over.",
    "cal_aftermath_1": "Remember the inspection. Take a moment to place the month. Leave the last 1.78 seconds to the latch.",
}


def actor_name(speaker):
    # One performer plays both sides of the dispatcher's conversations.
    return "Dispatcher" if speaker in ("You", "Operator") else speaker


def adjacent(lines, index):
    if not 0 <= index < len(lines):
        return ""
    entry = lines[index]
    who = entry["speaker"] or "Room"
    return who + " — " + entry["text"]


def rows(campaign=False, performances=None):
    if performances is not None:
        from mix import dry_take
    banks = [(SCRIPT, MANIFEST, "Opening"), (CODA, CODA_MANIFEST, "Aftermath")]
    scenarios = {}
    if campaign:
        scenarios = context()
        banks.append((CAMPAIGN, LONG_MANIFEST, "Campaign"))
    seen = set()
    for script, manifest, bank in banks:
        meta = json.loads(manifest.read_text()) if manifest.is_file() else {}
        source = json.loads(script.read_text())
        cassette = [scene for scene in CASSETTE if scene in source]
        for scene, lines in source.items():
            if scene in seen:
                continue
            seen.add(scene)
            situation, prompt = scenarios.get(scene, ("", ""))
            if scene.startswith("c2_idle_") and not situation:
                situation = "Routine call"
                prompt = "The dispatcher dials " + scene.removeprefix("c2_idle_")
            for index, entry in enumerate(lines):
                if not entry["speaker"]:
                    continue
                key = f"{scene}_{index}"
                neighbors, position = lines, index
                if scene in cassette:
                    neighbors = [source[part][0] for part in cassette]
                    position = cassette.index(scene)
                elif scene in ("c6_end_long_book", "c6_readback"):
                    neighbors = source["c6_end_long_book"] + source["c6_readback"]
                    if scene == "c6_readback":
                        position += len(source["c6_end_long_book"])
                record = meta.get(key, {})
                seconds = ""
                if record.get("source") == digest(entry):
                    seconds = f"{record['frames']/SR:.2f}"
                name = key + ".wav"
                status = "Recorded" if "recording" in record else "Scratch"
                if not seconds:
                    status = "Needs update" if record else "Unrecorded"
                if performances is not None:
                    wav = performances / name
                    if wav.exists():
                        dry_take(wav)
                        checksum = hashlib.sha256(wav.read_bytes()).hexdigest()
                        if checksum != record.get("recording"):
                            status = "Ready to mix"
                        elif not seconds:
                            status = "Review script change"
                        else:
                            status = "Mixed"
                    else:
                        status = "Missing dry recording"
                yield {
                    "actor": actor_name(entry["speaker"]), "character": entry["speaker"],
                    "file": name, "chapter": bank if bank != "Campaign" else scene[1],
                    "scene": scene, "situation": situation, "prompt": prompt,
                    "channel": route(scene, entry),
                    "direction": TAKE_DIRECTION.get(key, DIRECTION.get(scene, entry.get("delivery", ""))),
                    "preceding": adjacent(neighbors, position-1), "spoken": entry["text"],
                    "pronunciation": entry.get("say", ""), "following": adjacent(neighbors, position+1),
                    "reference_seconds": seconds, "status": status, "script_hash": digest(entry),
                }


def write(output, entries):
    roles = {}
    for row in entries:
        roles.setdefault(row["actor"], []).append(row)
    output.mkdir(parents=True, exist_ok=True)
    for who, lines in sorted(roles.items()):
        with (output / (who + ".csv")).open("w", newline="", encoding="utf-8-sig") as handle:
            sheet = csv.DictWriter(handle, fieldnames=lines[0])
            sheet.writeheader()
            sheet.writerows(lines)
        print(f"{who:12s} {len(lines):3d} lines")
    print(f"{len(roles)} performers, {sum(map(len, roles.values()))} distinct lines")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--campaign", action="store_true")
    parser.add_argument("--performances", type=Path)
    args = parser.parse_args()
    if args.output.resolve().is_relative_to(ROOT / "game"):
        parser.error("Keep private recording sheets out of public game exports")
    write(args.output, rows(args.campaign, args.performances))
