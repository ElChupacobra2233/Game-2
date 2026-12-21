"""Private acting notes, in booking and first-read priority order."""

# Title, what is personal here, first approach, alternate intention.
ROLES = {
    "Cal": (
        "Cal Mercer · Bus 7",
        "One of the nine passengers is your daughter. You make the little ones promises about "
        "rabbits, watch the mirror on a climb and know when the rear latch last opened. The "
        "driver at the booth is still you. The children can hear every word you give dispatch.",
        "Keep the kids steady by giving dispatch the exact detail in front of you.",
        "Address the child nearest the front seat through the words you give dispatch."),
    "Lenora": (
        "Lenora Pike · Medic 3",
        "You time the road in blind turns and shoulders. You know your father Ansel is in pain "
        "by the way he says hello. Dean at the gatehouse is your cousin. There is a full tank "
        "behind your seat. You can see the windows of the room you cannot get to.",
        "Make the next move possible. Find room for the truck or for someone on foot.",
        "Look at the patient or the place you last saw them. Let that change what reaches the mic."),
    "Kit": (
        "Kit · outgoing dispatcher",
        "You warmed the cup, marked the directory and still owe the night operator a coffee. "
        "You have heard the downspout all day. Your amber slicker has one replacement snap. "
        "Remember how close Pat is when the junction goes under.",
        "Give the next shift the one fact they need. Look up from the checklist.",
        "Imagine they have already reached for the wrong control. Help without embarrassing them."),
    "Ora": (
        "Ora Bell · Pine Rest Motor Court",
        "You give a guest a warm room before you promise one. Your husband Amos insists he can "
        "make it up the stairs. You know what he will try to prove if you agree. Your father "
        "set out cups for telephone girls long after their building went.",
        "Serve the caller first. Keep an ear on the room under the office.",
        "Amos might hear you. Give him the dignity of a little privacy."),
    "Dispatcher": (
        "Night dispatcher · You and Operator",
        "One performer, early thirties. You work the desk at 14 West Bench. Operator knows "
        "where your pencil is and offers to let you go home. Your own voice must be capable "
        "of extraordinary kindness while leaving you out of the record.",
        "You keep someone safe. As Operator, make an ordinary offer of relief.",
        "Do the exact same job for a caller you recognize. Keep the vowels and pace of both roles."),
    "Vega": (
        "Sheriff Vega · 155.7 MHz",
        "Kit caught a washout for you. You know Howard Quinn, but hearing his name in two "
        "voices is a poor reason to trust a call. Write it down. Make sure your deputy makes it back.",
        "Be the person who can give the next order even when tired.",
        "Let the patrol car go quiet for an instant before you key the radio."),
    "Tess": (
        "Tess · Fire 2",
        "A volunteer with a test lamp and a ruined coat. Two people can walk the pipe with "
        "oxygen. You also know exactly which cabinet can kill you. The sheriff covers your "
        "frequency if you never come out.",
        "Check something with your hands as you speak. Warn the crew in time.",
        "Let dispatch know you are still there without making a promise."),
    "Maris": (
        "Maris Snow · the Grange",
        "School secretary and Wren’s mother. You can take attendance anywhere with a golf "
        "pencil. Your six-year-old calls ice rocks. Two callers know where you forgot the "
        "words of her song. One door will stay shut.",
        "Count the people you can see. Keep the receiver steady near the door.",
        "Wren may hear your choice. Let her think you know exactly what to do."),
    "June": (
        "June Han · hydro control",
        "You left your sister’s wedding in a blue dress. You have shoes under one arm and a "
        "hem coming loose. You know what one gate release costs. A voice with the same "
        "authority and the same name has just given an order.",
        "Let the gauge, the wheel and the porch lights tell you when to speak.",
        "Give both calls the voice you would use to keep Dean at his post."),
    "Ruth": (
        "Ruth Rowe · Board 2",
        "The same call can have two entries nine minutes apart. Someone needs to know which "
        "one you made, and your sister needs a copy of the tape. Stay on the circuit long "
        "enough for another person to say a name back.",
        "Read while you write. Give the person at the other desk time to catch up.",
        "Think of your sister listening to this copy much later."),
    "Ira": (
        "Ira Cole · packing shed and rail",
        "You keep the shed keys in your teeth. You know the missing step, the track grade "
        "and which crew member is still waiting for his sister. Vic Ford is your brother.",
        "Get the people behind you to high ground. Check over your shoulder.",
        "You are close enough to one of the crew for them to catch the good or bad news first."),
    "Bea": (
        "Bea Levin · East Ridge Market",
        "A teenage clerk, played by an adult. Boss’s van, till, aunt Nita, the baby, Sol’s "
        "number in a shoe. You have time for only one of these and might get fired for choosing. "
        "Your brother talks baseball to stay on the line.",
        "Move faster than the person who might say no.",
        "Put one object down. Let the request cost you a little more."),
    "Lyle": (
        "Lyle Fitch · outside telephone crew",
        "Retired, slightly hard of hearing, on the cable crews in 1965. You remember a hand "
        "behind a curtain. Your apprentice Mari Peck can still hear her mother reading the "
        "scores. A working circuit is a personal thing.",
        "Talk the caller through the action while untangling a cord.",
        "Listen for the far end of the line. See how few words you need to get them through."),
    "Parr": (
        "Jean Parr · 1965 board supervisor",
        "Forties. You signed J.P. Six calls will become one accounting entry. You can hear "
        "the people at the other end while you do it. Ruth is still beside you.",
        "Keep the list moving at a practical pace.",
        "Spend a second on an individual caller, then finish the entry anyway."),
    "Pete": (
        "Pete Ames · 1965 cassette",
        "Thirties. You need the bus to come for you. You know the width of the bend.",
        "Ask a practical question and trust the answer.",
        "Let them hear how badly you need a seat without asking for one."),
    "Wesley": (
        "Wesley Du · 1965 cassette",
        "Twenties. You can hear a dog close by. Wait for the bark.",
        "Find out whether someone else can hear it too.",
        "You have a question about yourself. Lose your nerve before you can ask it."),
    "Glen": (
        "Glen Yates · 1965 cassette",
        "Forties or fifties. You address the supervisor as ma’am. Your request for the time "
        "is how someone will place the two sides of this call.",
        "Wait for her pencil. Ask the time as a small favor.",
        "Make sure your name made it down before asking anything else."),
}

# Keep words fixed for captions. Each alternate is an action for the performer.
ALTERNATES = {
    "handover_0": "Touch the cold side of the cup. The last shift said something about it.",
    "handover_1": "Wait for the next bang after “downspout”. Try to laugh it off for their sake.",
    "handover_3": "Find the Pine Rest before giving the frequency. Let their hand catch up on the dial.",
    "handover_5": "You nearly forgot the filing step. Slip it in before you put the paper down.",
    "handover_6": "Stop the tape, think better of it, and come back for the warning.",
    "bus_present_0": "The stain is on the pad of your thumb now. Put the delay after your name.",
    "bus_river_1": "Look again after “gone”. The end of the roadway moves while you are talking.",
    "bus_river_3": "The latch catches on “please”. Keep the negative clear. Let the hand take the strain.",
    "bus_river_5": "Name what you see from left to right as the glass fogs.",
    "bus_river_6": "She looked away when the glass went. Wait until she finds your eyes.",
    "bus_saved_0": "Use the mirror to check each seat before you let yourself see the bridge.",
    "bus_saved_1": "The first count goes to dispatch. The second is the one you needed to hear.",
    "bus_saved_2": "Find a gap for the lights. Spend the last breath realizing the bus is too wide.",
    "bus_lost_0": "You saw the roof before the call. Keep requesting lights until you can name it.",
    "medic_blocked_1": "You recognize the bus. Take the edge off the complaint before the driver can hear it.",
    "medic_blocked_2": "You know who is in six. Get the whole request for a runner out on one easy breath.",
    "medic_blocked_4": "Ora is still on the other line. Keep listening after “gone”. Admit the last part to yourself.",
    "medic_saved_1": "The man is waiting with his hand out for the receiver. The offer is quite literal.",
    "motel_1": "Correct yourself quickly when you picture the bed upstairs. Let the hospitality return.",
    "motel_alarm_1": "Look for headlights in the motel lot. Ask for the reassurance only when there are none.",
    "motel_lost_0": "Make the line free for his sister. Keep your hand on the cradle through the last word.",
    "window_warning_0": "Speak low enough to keep him looking in the other direction. Let the last consonants through.",
    "self_0": "You have already opened that door once. You have seconds to keep it from happening.",
    "behind_0": "Offer to finish the last entry for them. The chair will move in the silence.",
    "operator_photo_0": "The glare makes it hard to see. Ask for a small favor.",
    "relay_shock_3": "The first warning is for the operator. The second time the water has moved. Let it change the pace.",
    "c2_wren_danger_3": "You have been correcting her all night. Hear who moved only when you say it.",
    "c3_tower_leads_0": "Point to each end of the cable. Say “lead” to rhyme with “feed” on the second sentence.",
    "c3_masons_safe_0": "Speak “Mrs. Dunn” as a single name. Check the driver is letting go of the keys before you say where they went.",
    "c4_ident_wait_0": "Ask dispatch to stay with you. The bolt has already moved a fraction.",
    "c4_ident_danger_3": "Try opening one hand. You cannot take the risk without a witness.",
    "c4_gravel_word_0": "Check that Sol has heard the first bit before giving him the part about the baby.",
    "c4_return_danger_1": "Keep the breath after “South” short and unforced. You can see Dean’s hands. Get him clear of the wheel.",
    "c4_return_slicker_0": "The other person might be losing the connection. Get their attention back.",
    "c4_return_dress_0": "You have just caught the loose hem on a bolt. Keep your answer as ordinary as your name.",
    "c4_check_lenora_0_1": "This is the first thing those two men have agreed to do together in nine years.",
    "c5_lights_loss_0": "You thought you would tell Pat’s wife a different story.",
    "c6_last_sacrifice_1": "Keep the final T on “it”. Listen before you ask another person to stay all night.",
    "c6_roll_pikes_0": "Dean has already gone. The fifth person is the only one left to worry about.",
    "c6_end_long_book_0": "Turn the paper over. One copy is too faint to read.",
    "c6_end_unattended_0": "You think the other person missed a letter. Start again.",
    "c6_end_unattended_1": "Set the pencil down. You are worried about the person at the other end. Leave the question open.",
    "c6_readback_0": "Say his name to Ruth first. Confirm the carbon while you are still looking at his signature.",
}

# Session titles for early branches where there is no campaign case metadata.
EARLY = (
    ("Start of shift", "handover checkin weather"),
    ("The empty beds", "motel motel_patient motel_past"),
    ("Before the turn", "cal_early bus_present bus_repeat bus_clue cross_cider cross_quarry cross_ridge "
                        "bus_warn bus_wrong vega_bus vega_pin vega_quarry vega_ridge vega_other intercept too_late"),
    ("Nine minutes ahead", "bus_river medic_blocked medic_bridge relay_shock"),
    ("A changed route", "bus_saved bus_confirm cal_ridge cal_pass medic_taken medic_ridge medic_fire "
                        "medic_clinic medic_clinic_loss clinic_driver"),
    ("Cider after the crossing", "bus_lost river_report cal_aftermath cal_list"),
    ("Room six", "motel_recognizes motel_alarm motel_hall motel_saved motel_lost medic_saved medic_present "
                 "medic_explain medic_rolling medic_go medic_late medic_confirm medic_lost medic_van "
                 "clinic_call clinic_run clinic_confirm clinic_after_loss fire_run fire_late fire_safe "
                 "fire_busy fire_on_foot ridge_access"),
    ("The old exchange", "fire_check bridge_radio relay_dark relay_call relay_crew relay_advice relay_isolated "
                         "relay_cleared relay_coming relay_fire relay_police relay_late relay_grief relay_thanks "
                         "relay_busy relay_guide relay_police_detour relay_fire_detour relay_detour_late"),
    ("The return circuit", "archive exchange exchange_bus exchange_grief operator_open operator_notes "
                           "operator_photo operator_dark operator_steps operator_motel operator_air self "
                           "window_warning behind readback booth"),
    ("County on the radio", "vega_report vega_tower"),
    ("Daybreak", "coda_vega coda_ora coda_present coda_old"),
)
EARLY_SCENES = {scene: title for title, scenes in EARLY for scene in scenes.split()}

# Give the reader the other end of a branch, especially on a one-line pickup.
# These are circumstances to play. The quoted script is still the only dialogue.
PROMPTS = {
    "handover": "Saturday. You stayed long enough to get the next operator started.",
    "checkin": "The school gym is being evacuated. There is still time to find beds.",
    "motel": "A night dispatcher needs somewhere to put nine schoolchildren.",
    "motel_past": "Somebody asks about the lights near the telephone building.",
    "motel_patient": "Dispatch asks if Amos can manage the stairs.",
    "bus_river": "The crossing bell is still sounding as the road goes out from under you.",
    "bus_present": "You have just left the school. Nobody has mentioned the bridge.",
    "bus_repeat": "Same operator again. You have both hands on the wheel now.",
    "bus_clue": "Dispatch asks which way you usually go.",
    "cross_cider": "Dispatch names your crossing. Wait to hear whether the route changes.",
    "cross_quarry": "The operator names a bridge the county closed earlier.",
    "cross_ridge": "You have been asked about the high road. You are down by the tracks.",
    "bus_wrong": "The dispatcher warned you about a bridge that already has barricades.",
    "bus_warn": "You have a clear request to avoid the bridge.",
    "bus_confirm": "The operator wants to know if you made the turn.",
    "bus_saved": "You took the Ridge. Keep an eye on the mirror. A vehicle is closing on you.",
    "intercept": "Commit yourself to the bus. You will be unavailable for other calls.",
    "too_late": "You cannot reach the school turn before Cal does.",
    "bus_lost": "You are first to the bank. A piece of yellow is showing in the current.",
    "cal_early": "Dispatch called before the last children boarded.",
    "cal_ridge": "Someone wants a word with you on the detour.",
    "cal_pass": "The driver behind you needs to come through.",
    "cal_aftermath": "After the rescue a boy keeps recalling a different night.",
    "cal_list": "The head count in your mirror and the count getting off are different.",
    "vega_pin": "Dispatch wants your help before they have placed the crossing.",
    "vega_bus": "The dispatcher is trying to place a route on the map.",
    "vega_quarry": "The pin is on Quarry. The bell on the recording is a railroad bell.",
    "vega_ridge": "The pin is on the high road. Get them to trace the low one.",
    "vega_other": "You need a precise location for an interception.",
    "vega_report": "A question about Kit brings the last room count back to you.",
    "vega_tower": "They are considering shutting down the whole station.",
    "medic_present": "Still at County. Someone is asking for a unit.",
    "medic_blocked": "You have been following the school bus for a mile. The motel is in sight.",
    "medic_bridge": "The low road is gone. The bottle you needed was in the truck all along.",
    "medic_saved": "Amos is sitting up. The county report says he died.",
    "medic_lost": "Your next call is to the coroner. Give a name and the time.",
    "medic_ridge": "Dispatch is trying to make room for your truck. The bus is already there.",
    "medic_taken": "Dispatch offers the Ridge for a job that cannot wait.",
    "medic_go": "The Ridge is open. You can commit to a time.",
    "medic_late": "There is less time left than it takes to drive there.",
    "medic_explain": "They need a way to bring the oxygen over on foot.",
    "ridge_access": "Somebody wants to know exactly how wide the high road is.",
    "motel_alarm": "Amos stayed downstairs. You thought the driver was on his way.",
    "motel_recognizes": "Recognize the voice that asked for the beds.",
    "motel_hall": "Somebody asks whether you have another bottle on the premises.",
    "motel_saved": "Amos has a message for the people who came out.",
    "motel_lost": "Nobody made it in time. The next call should be from his sister.",
    "clinic_call": "Every room you promised the school could go to the clinic instead.",
    "clinic_after_loss": "The clinic can come in because the bus will never arrive.",
    "clinic_driver": "Patients have taken the children’s beds. You could still use one pillow.",
    "relay_shock": "An open receiver. The cord disappears under the water. See the light change.",
    "relay_dark": "Your lamp goes out. You have enough time to see someone on the landing.",
    "relay_late": "There is time left for a switch, no time left for a crew.",
    "relay_grief": "You had Tess on the radio a moment ago.",
    "bridge_radio": "Dispatch wants to separate the sounds of two stations from a crossing bell.",
    "weather": "A routine bulletin. Read to drivers who can barely see the next bend.",
    "river_report": "People may be tempted to pass on the only road left.",
    "archive": "An ordinary test on Board 2 in November 1965 is refusing to stay on the tape.",
    "exchange": "You have arrived for relief. The dispatcher could use a break.",
    "exchange_bus": "Nine names are still legible. Offer to keep them.",
    "exchange_grief": "A mother is waiting for news that somebody has to deliver.",
    "self": "You are calling yourself from the far side of the decision.",
    "behind": "The door, a hand over the mouthpiece, then the chair beside the listener.",
    "readback": "You have been asked to authenticate yourself with the first entry.",
    "booth": "Call dispatch from outside the window. The receiver is still dripping.",
    "window_warning": "Somebody is about to look at a person who can look back.",
    "operator_motel": "You have the answer to a shortage of beds.",
    "operator_air": "The caller wants to know whether the night operator is still there.",
    "medic_rolling": "You have a bottle with you. The other space has to stay free.",
    "medic_fire": "A light has come on under the pipes. The crew is making the crossing.",
    "medic_confirm": "The dispatcher needs you to clear the call.",
    "medic_van": "You heard a different vehicle report in from the motel.",
    "medic_clinic": "You have another patient care team at the motel and nine children still out.",
    "medic_clinic_loss": "Amos has oxygen. Boats have gone out for the school bus.",
    "clinic_run": "You have said yes to the clinic. Someone needs to cover the broken glass.",
    "clinic_confirm": "You can see the medics at work now.",
    "fire_check": "Two people from your crew are available for a run.",
    "fire_run": "Send both people on the walk. You will be on your own.",
    "fire_late": "You have less time than a safe walk would take.",
    "fire_busy": "Your crew have not returned from the oxygen run.",
    "fire_safe": "Your crew has reached Amos. You hear how he is breathing.",
    "fire_on_foot": "Both of your people are still crossing the bridge.",
    "relay_call": "You came looking for a trapped woman. Now the door has jammed behind you.",
    "relay_advice": "Dispatch can cut your power and lose the whole valley on the same switch.",
    "relay_fire": "Someone got through to your crew. Let the operator hear the estimate.",
    "relay_police": "The exchange door needs to come off. You can get there with a pry bar.",
    "relay_crew": "They got the door off. You want to make good on the ruined coat.",
    "relay_thanks": "Your shoes and your questions are still inside the exchange.",
    "relay_busy": "You are leading a school bus along the only open road.",
    "relay_coming": "You can hear someone working on the padlock.",
    "relay_cleared": "It is over. You can see a light above the sidewalk where dispatch should be.",
    "relay_isolated": "Both the room and the water are dark. Feel for a way out.",
    "relay_guide": "A crew approaching from the meter side will have to turn back.",
    "relay_detour_late": "The longer way round puts the crew on the wrong side of the deadline.",
    "relay_fire_detour": "The mill route adds minutes to a rescue you are waiting for.",
    "relay_police_detour": "You have to leave the car and finish on foot.",
    "operator_open": "Your colleague opened the door for you. Take the seat.",
    "operator_notes": "A hand is covering the last entry you need to copy.",
    "operator_photo": "Someone turned the picture over and the light moved with it.",
    "operator_steps": "You are on the way to the office. The hall light would help.",
    "operator_dark": "The power has failed. The valley’s calls are coming through your board.",
    "coda_present": "Wait until they call your name. Give them one word.",
    "coda_ora": "The child in room six is awake. Describe what she told you.",
    "coda_vega": "The children are all accounted for. You can see someone in the lot.",
    "coda_old": "A familiar voice has reached your board. Take the next call.",
}
