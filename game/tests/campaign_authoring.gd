extends SceneTree
## Lint authored content, then hear the catalog through public commands.
## This checks game text and scene reachability, independently of audio rendering.
const Campaign = preload("res://campaign/campaign.gd")
const F = preload("res://tests/campaign_fixture.gd")
const NUMBERS := ["4820","6550","4419","4170","5036","3103","2174","6211","0009","0188","0037","1406"]
const CHANNELS := ["154.3","155.7","162.4","150.9"]
const SPECIAL := ["dark_pair","final_dark","clinic","word_delivered","camp_wet","ridge_wet","mill_wet",
    "bus_saved","tess_alive","code","old_carrier","medic_saved","dub_matched","pike_van"]
var s
var catalog: Dictionary
var messages: Array
var transcript: Dictionary
var seen := {}
var offers := {}
var endings := {}
var errors := {}
var checks := 0
var blank: Dictionary
var probes := 0

func verify(ok: bool, name: String) -> void:
    checks += 1
    if not ok:
        errors[name] = true

func _initialize() -> void:
    s = Campaign.new()
    s.line.connect(_clip)
    blank = s.dump()
    catalog = JSON.parse_string(FileAccess.get_file_as_string(Campaign.VOICES))
    messages = JSON.parse_string(FileAccess.get_file_as_string(Campaign.CALLBACKS))
    transcript = JSON.parse_string(FileAccess.get_file_as_string("res://art/transcripts.json"))
    _schema()
    _shared_wires()
    _sweep(true)
    _sweep(false)
    _special()
    _evidence()
    _personal()
    _cassette()
    for scene in catalog:
        for i in catalog[scene].size():
            var key: String = scene+"_"+str(i)
            verify(seen.has(key),"No public route to "+key)
    for id in s.book:
        for choice in s.book[id].choices:
            var command: String = "order:"+id+":"+choice.id
            verify(offers.has(command),"Missing public choice "+command)
    verify(endings.size()==7,"Seven endings reachable")
    for problem in errors:
        printerr("FAIL ",problem)
    print("Campaign authoring • %d clips • %d menu actions • %d checks • %d failures" % [seen.size(),probes,checks,errors.size()])
    quit(int(not errors.is_empty()))

func _clip(id: String, speaker: String, text: String) -> void:
    var pair := id.rsplit("_",true,1)
    if not catalog.has(pair[0]):
        return
    var clip: Dictionary = catalog[pair[0]][int(pair[1])]
    if not seen.has(id):
        verify(clip.speaker==speaker and clip.text==text,"Playback drift "+id)
        seen[id] = true

func _terms(terms: Array,id: String, previous: Array, flags: Array, available_orders: Array) -> void:
    for raw in terms:
        var fields: PackedStringArray = raw.trim_prefix("!").split(":")
        var why: String = id+" • bad condition "+raw
        match fields[0]:
            "order": verify(fields[1] in available_orders,why)
            "case": verify(fields[1] in previous,why)
            "patch": verify(fields.size()==3 and int(fields[1]) in range(1,7) and int(fields[2]) in range(1,7),why)
            "gate": verify(int(fields[1]) in range(4),why)
            "flag": verify(fields[1] in flags,why)
            "seen": verify(fields[1] in transcript or (id=="self" and fields[1]=="double"),why)
            "door": verify(fields[1] in ["open","hold","readback","silent"],why)
            "power": verify(fields.size()==1,why)
            "trust": verify(fields.size()==3 and fields[2].is_valid_int(),why)
            "ending": verify(id=="last" and fields.size()==2 and fields[1] in Campaign.Relief.OUTCOMES,why)
            "evidence","losses": verify(fields[1].is_valid_int(),why)
            _: verify(false,why)

func _schema() -> void:
    var earlier := []
    var flags := SPECIAL.duplicate()
    var before := Campaign.TRANSITIONS[1]
    var last := {}
    for id in s.book:
        var c: Dictionary = s.book[id]
        var deadline: float = c.at+Campaign.LEAD
        verify(c.at > before,"chronological start "+id)
        verify(not id in ["bus","medic","relay"],"reserved ID "+id)
        verify(not last.has(deadline),"unique stamp "+id)
        verify(c.at>=Campaign.TRANSITIONS[int(c.chapter)-1] and deadline<=(Campaign.TRANSITIONS[int(c.chapter)] if c.chapter<6 else Campaign.FINISH),"chapter bounds "+id)
        verify(c.label.length()<=16 and c.goal.length()<=100,"display length "+id)
        if id not in ["self","lights","last"]:
            verify(c.has("lead"),"missing forecast clue "+id)
        if c.has("lead"):
            var via:String = c.lead.via
            verify(via in c.calls or via in CHANNELS,"no contact after hang-up "+id)
            var warnings := [c.danger]
            for variant in c.get("versions",[]):
                warnings.append(variant.scene)
            verify(not c.lead.after.is_empty(),"missing clue sentence "+id)
            for cue in c.lead.after:
                var pair:PackedStringArray = cue.rsplit("_",true,1)
                var after:int = int(pair[1])
                verify(pair[0] in warnings and after in range(1,catalog[pair[0]].size()),"unknown warning "+cue)
                verify(s.listens_for(cue) and s._leads.get(cue)==id,"unclaimed or duplicate cue "+cue)
                verify(not catalog[pair[0]][after].speaker.is_empty(),"empty sound cannot give away a solution "+cue)
        verify(not c.rules.is_empty(),"no solution "+id)
        verify(not c.proof.is_empty(),"no physical clue "+id)
        for doc in c.proof:
            verify(transcript.has(doc),"missing document "+doc)
        for key in ["danger","safe","report","loss"]:
            if c.has(key):
                verify(s._clips.has(c[key]),"missing take "+c[key])
        for number in c.calls:
            verify(number in NUMBERS and catalog.has(c.calls[number]),"invalid contact "+id+" "+number)
        var ids := []
        var orders := []
        for choice in c.choices:
            verify(not choice.id in ids,"duplicate choice "+id+"."+choice.id)
            ids.append(choice.id)
            if not choice.get("ask",false):
                orders.append(choice.id)
            verify(choice.via in NUMBERS or choice.via in CHANNELS,"unknown device "+id+"."+choice.id)
            verify(catalog.has(choice.voice),"missing response "+choice.voice)
            if choice.has("confirmed_voice"):
                verify(not choice.get("ask",false) and choice.voice!=choice.confirmed_voice and catalog.has(choice.confirmed_voice),
                    "bad confirmation "+id+"/"+choice.id)
            verify(choice.get("eta",0)+choice.get("wet_penalty",0)<Campaign.LEAD,"infeasible travel "+id+"."+choice.id)
            if choice.has("depart_with"):
                verify(s._required_lead(id,choice)>0. and not choice.has("eta") and not choice.get("ask",false),
                    "missing shared departure "+id+"/"+choice.id)
            if choice.has("unit"):
                verify(Campaign.UNITS.has(choice.unit),"unknown responder "+id)
                verify(choice.eta>0 and choice.busy>0,"missing resource time "+id)
            _terms(choice.get("needs",[]),id,earlier,flags,[])
        for path in c.rules:
            _terms(path,id,earlier,flags,orders)
        for version in c.get("versions",[]):
            _terms(version.when,id,earlier,flags,orders)
            verify(catalog.has(version.scene),"missing replacement "+id)
        for note in c.get("ledger",[]):
            _terms(note.when,id,earlier,flags,orders)
            verify(not note.when.is_empty() and note.entry is String and note.entry.length() in range(1,86),
                "invalid result entry "+id)
        earlier.append(id)
        flags.append(c.flag)
        last[deadline]=id
        before=c.at
    verify(s.book.size()==26,"expected 26 additional forecasts")
    # A caption must complete exactly one mailbox entry. Reusing a scene
    # between two different callers would strand one with a PART marker.
    var identifiers: Dictionary = {}
    for message in messages + s._checkins.values():
        verify(not identifiers.has(message.id),"duplicate mail key "+message.id)
        identifiers[message.id]=true
        for take in message.variants:
            var cue := "%s_%d" % [take.scene,catalog.get(take.scene,[]).size()-1]
            verify(s._mail_ends.get(cue)==message.id and not s._leads.has(cue),
                "mail completion belongs to "+message.id+" / "+cue)
    var prior := 0.0
    for event in messages:
        verify(event.at>prior and event.until>event.at,"overlapping callbacks "+event.id)
        prior=event.until
        verify(event.variants.back().when.is_empty(),"callback lacks default "+event.id)
        _terms(event.get("urgent",[]),event.id,earlier,flags,[])
        for variant in event.variants:
            verify(variant.number in Campaign.CONTACTS and catalog.has(variant.scene),"callback content "+event.id)
            _terms(variant.when,event.id,earlier,flags,[])
        for id in s.book:
            verify(s.book[id].at < event.at or s.book[id].at > event.until,"phone conflict "+id)
    for prompt in s._checkins.values():
        verify(prompt.via in NUMBERS or prompt.via in CHANNELS,"personal contact "+prompt.id)
        verify(prompt.has("topic") and prompt.topic.length() in range(1,21),"follow-up topic "+prompt.id)
        verify(prompt.after=="opening" or s.book.has(prompt.after),"personal order "+prompt.id)
        verify(prompt.variants.back().when.is_empty(),"personal default "+prompt.id)
        var first: float = Campaign.TRANSITIONS[1] if prompt.after=="opening" else s._deadline(prompt.after)
        verify(prompt.suggest[0]>=first and prompt.suggest[1]-prompt.suggest[0]>=60,"contact window "+prompt.id)
        if prompt.has("file_at"):
            verify(first<=prompt.file_at and prompt.file_at<prompt.suggest[0],"file before reminder "+prompt.id)
        for id in prompt.get("during",[]):
            var live: Dictionary = s.book.get(id,{})
            verify(not live.is_empty(),"unknown live topic "+prompt.id)
            if not live.is_empty():
                var connected: bool = prompt.via in live.calls or live.choices.any(func(route): return route.via==prompt.via)
                verify(connected and s._deadline(id)>first,"unreachable live topic "+prompt.id+"/"+id)
        for incident in s.book.values():
            verify(incident.at<prompt.suggest[0] or incident.at>=prompt.suggest[1],"avoid a ringing forecast during "+prompt.id)
        _terms(prompt.needs,prompt.id,earlier,flags,[])
        for variant in prompt.variants:
            _terms(variant.when,prompt.id,earlier,flags,[])
            verify(catalog.has(variant.scene) and catalog[variant.scene][0].speaker==prompt.bond,"personal answer "+variant.scene)
    for scene in catalog:
        verify(not catalog[scene].is_empty(),"empty scene "+scene)
        for clip in catalog[scene]:
            verify(clip.text.length()<=115 and not clip.text.is_empty(),"caption length "+scene)
            if clip.speaker == "":
                verify(clip.has("cue") and clip.text.begins_with("[") and clip.text.ends_with("]"),"missing sound caption "+scene)
    for number in NUMBERS.slice(0,9):
        verify(number in transcript.roster,"roster "+number)

func _leads_for(id:String) -> Array:
    var leads := []
    for path in s.book[id].rules:
        for test in path:
            if test.begins_with("patch:") and test not in leads:
                leads.append(test)
    return leads

func _shared_wires() -> void:
    # A patch can displace another call at either end. Keep future conflicts
    # visible to authors even if the usual route uses independent hardware.
    var previous := []
    var conflicts := {}
    for id in s.book:
        for prior in previous:
            if s.book[id].at>=s._deadline(prior):
                continue
            for a in _leads_for(prior):
                for b in _leads_for(id):
                    if a==b:
                        continue
                    if a.get_slice(":",1)==b.get_slice(":",1) or a.get_slice(":",2)==b.get_slice(":",2):
                        conflicts[prior+"/"+id]=true
        previous.append(id)
    # These pairs have contextual hold instructions and an exercised
    # transfer route in campaign_test. Review the handoff on any new pair.
    verify(conflicts=={"ident/register":true,"warning/last":true},
        "review shared cords, current collisions "+str(conflicts.keys()))

func _menu(context: String) -> void:
    var save: Dictionary = s.dump()
    var menu: Dictionary = s.options(context)
    for id in menu:
        s.restore(save)
        offers[id] = true
        verify(menu[id].length() <= 57 and not menu[id].is_empty(),"label "+id+" too long")
        verify(not "|" in id,"reserved UI delimiter "+id)
        s.act(id)
        probes += 1
    s.restore(save)

func _probe() -> void:
    var point: Dictionary = s.dump()
    for number in NUMBERS:
        s.restore(point)
        if s.ringing=="beige":
            F.receive(s)
        s.act("dial:"+number)
        _menu("call")
        if number=="0009":
            F.acts(s,["hangup","dial:0009"])
    for freq in CHANNELS:
        s.restore(point)
        s.act("radio:"+freq)
        _menu("radio:"+freq)
    s.restore(point)
    _menu("crt")
    if "mailbox" in s.options("crt"):
        s.act("mailbox")
        _menu("crt")
    s.restore(point)

func _sweep(save: bool) -> void:
    s.restore(blank)
    if save:
        F.opening(s)
    else:
        F.opening(s,"none","none","none")
    for id in s.book:
        F.until(s,s.book[id].at)
        F.receive(s)
        _probe()
        if id=="self":
            s.tick(3.0)
            s.act("peephole")
            _menu("door")
        if save:
            for action in F.BEST[id]:
                F.command(s,id,action)
            _probe()
    F.until(s,Campaign.FINISH)
    endings[s.ending_id]=true

func _special() -> void:
    s.restore(blank)
    F.acts(s,["roster","archive","relief"])
    for number in Campaign.ROSTER:
        F.acts(s,["dial:"+number,"hangup"])
        verify(s.state.voice!="wrong","early dial "+number)
    verify(not s._flag("code"),"daytime line has no old board")
    F.until(s,Campaign.MIDNIGHT)
    F.acts(s,["dial:0037","hangup"])
    verify(s._flag("code"),"test comes up at midnight")
    F.until(s,Campaign.TRANSITIONS[1])
    verify(s._flag("code"),"retain early evidence through handover")
    s.restore(blank)
    F.opening(s,"none","clinic","crew")
    F.route(s,"spur")
    F.acts(s,["mailbox","mail:c2_pillow","mail_back"])
    verify(s.state.voice=="c2_pillow_3","clinic took the beds even when the bus was lost")
    s.restore(blank)
    F.opening(s,"call","clinic","crew")
    F.route(s,"release")
    F.respond(s,"release",["telemetry:3"])
    F.until(s,3840)
    F.acts(s,["replay:camp"])
    F.command(s,"camp","trail")
    F.respond(s,"wren",F.BEST.wren)
    F.until(s,4460)
    F.acts(s,["beige","hangup","dial:6550","deliver:sol","hangup","dial:4419","hangup"])
    F.until(s,7560)
    F.receive(s)
    _probe()
    s.restore(blank)
    F.opening(s)
    var first:Dictionary=s.dump()
    F.route(s,"gravel")
    F.respond(s,"gravel",["high"])
    F.until(s,s.state.orders.gravel.eta)
    F.acts(s,["mailbox","mail:c2_baby","mail_back","dial:6550","deliver:sol","hangup"])
    verify(s.state.voice=="c4_gravel_word","Ira passes the news to a crew already on high ground")
    s.restore(first)
    F.route(s,"ident",{"wren":[],"carbon":[]})
    F.respond(s,"ident",["voices","patch:3:5"])
    F.until(s,s.book.register.at)
    F.receive(s)
    F.acts(s,["dial:5036","order:register:file","hangup"])
    verify(s.state.voice=="c4_wait_register","Wren has priority on the recorder")
    s.restore(first)
    F.route(s,"badge")
    F.respond(s,"badge",["patch:5:5","tape"])
    verify(s.state.voice=="c4_badge_confirm","Vega accepts live recorder")
    s.tick(1.)  # Skip the default fixture’s dial of 0037 on this call.
    F.route(s,"register")
    F.respond(s,"register",["witness"])
    verify(s.state.voice=="c4_register_witness","Lyle still needs the test")
    s.restore(first)
    F.route(s,"self")
    var before: Dictionary = s.dump()
    F.receive(s)
    s.tick(3.)
    F.acts(s,["door","hold","replay:self"])
    verify(s.state.voice=="c5_self_cold","speak through the unobserved door")
    for choice in ["hold","open","readback"]:
        s.restore(before)
        F.respond(s,"self",[choice])
        s.act("replay:self")
        F.until(s,10400)
        _probe()
    s.restore(blank)
    F.opening(s,"none","crew","patrol")
    F.route(s,"last",{"roll":[]})
    F.receive(s)
    _probe()
    for variant in [
        {"self":["open"], "copy":["unplug:5"]},
        {"warning":["patch:6:3"],"last":[]},
        {"roll":[],"warning":["unplug:1"],"last":[]},
        {"last":["patch:5:6","patch:6:5"]},
        {"last":[]},
        {"roll":[],"warning":[]}
    ]:
        s.restore(before)
        F.route(s,"",variant)
        endings[s.ending_id]=true
    for gear in [["patch:5:6","patch:6:5"],["patch:6:3"]]:
        s.restore(before)
        F.route(s,"warning")
        F.respond(s,"warning",gear)
        s.act("replay:warning")
        F.until(s,12960)
        F.receive(s)
        if "patch:6:3" in gear:
            s.act("dial:5036")
            verify(s.state.voice=="c6_live_hold","Lyle can hear the old cord carrying the siren")
            s.act("hangup")
        F.until(s,13125)
        s.act("replay:last")

func _evidence() -> void:
    s.restore(blank)
    F.opening(s)
    var data:Dictionary=s.dump()
    F.route(s,"ident",{"wren":[]})
    F.receive(s)
    F.acts(s,["patch:3:5","dial:4170","order:ident:test"])
    _menu("call")
    s.act("hangup")
    _menu("crt")
    F.route(s,"return")
    F.receive(s)
    F.command(s,"return","slicker")
    _menu("crt")
    s.restore(data)
    F.route(s,"hush")
    F.acts(s,["dial:3103","personal:c4_check_lenora","heard:c4_check_lenora_0_1","hangup"])
    F.route(s,"roll")
    F.receive(s)
    s.act("dial:3103")
    _menu("call")
    s.restore(data)
    F.route(s,"warning")
    F.respond(s,"warning",["patch:1:3","on","patch:5:5","patch:6:6"])
    F.until(s,s._deadline("warning"))
    var last:Dictionary=s.dump()
    F.until(s,s.FINISH)
    s.restore(last)
    s.act("replay:last")
    s.finish_take("c6_last_safe_2")
    _menu("crt")

func _personal() -> void:
    # Help Ora and Quinn without building familiarity in the handover.
    s.restore(blank)
    F.until(s,960)
    F.receive(s)
    F.acts(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    F.until(s,1320)
    F.receive(s)
    F.acts(s,["radio:154.3","fire_run"])
    F.until(s,2430)
    F.route(s,"gravel",{"release":["telemetry:1"]})
    F.until(s,7696)
    F.receive(s)
    F.command(s,"gravel","high")
    _probe()
    # Family members can have different fates on a single shift.
    for changes in [
        {"tower":[],"return":[],"grange":[],"hush":[]},
        {"party":[],"carbon":[],"gravel":[]},
        {"release":["telemetry:3"]}
    ]:
        s.restore(blank)
        F.opening(s,"call","clinic","crew")
        F.route(s,"tower",changes)
        if changes.has("release"):
            F.acts(s,["mailbox","mail:c2_baby","mail_back","dial:6550","deliver:sol","hangup"])
        F.route(s,"slope",changes)
        _probe()

func _cassette() -> void:
    s.restore(blank)
    F.until(s,s._deadline("carbon"))
    for part in Campaign.DUB_PARTS:
        s.act("dub:"+part)
        verify(s.state.voice=="c3_dub_"+part,"cassette part "+part)
        verify(catalog[s.state.voice][0].channel=="tape","cue treatment "+part)
    verify("time" in catalog.c3_dub_line3[0].text,"request on third incoming excerpt")
    verify("Twelve forty-six" in catalog.c3_dub_desk3[0].text,"time answer on third desk excerpt")
    verify("00:46" in transcript.carbon,"time on the C–2 slip")
    s.act("dub:matched")
    _menu("crt")
    s.act("dial:5036")
    _menu("call")
