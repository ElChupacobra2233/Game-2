extends RefCounted
## Public actions for deterministic campaign tests. No state editing.
const Campaign = preload("res://campaign/campaign.gd")
const BEST := {
    "grange":["yard"], "spur":["drag"], "release":["telemetry:2"], "camp":["trail"],
    "wren":["ice"], "tower":["carrier"], "ward":["stairs"], "party":["patch:6:4"],
    "sign":["patch:4:2"], "carbon":["patch:6:5"], "masons":["hall"],
    "badge":["archive","relief","dial:0037","hangup","read"], "gravel":["high"],
    "booth":["sleeve"], "ident":["ear"], "register":["inquest","patch:6:5"],
    "return":["brake"], "self":["readback"], "lights":["off"], "rescue":["patch:2:1"],
    "hush":["patch:6:6"], "copy":["patch:5:5"], "slope":["telemetry:3"],
    "roll":["walk"], "warning":["carrier"], "last":["on","patch:6:6","patch:5:5"]
}

static func acts(s, sequence: Array) -> void:
    for code in sequence:
        s.act(code)

static func until(s, timestamp: float) -> void:
    s.tick(timestamp - s.time)

static func receive(s) -> void:
    if s.ringing == "red":
        s.act("red")
        if "self" in s.state.active and s.state.voice == "self":
            s.act("heard:self_0")
        if s.state.voice == "c5_lights_danger":
            acts(s,["heard:c5_lights_danger_2","heard:c5_lights_danger_3"])
        # This fixture listens to each forecast. Tests that drop calls
        # deliberately dispatch "red" and "hangup" themselves.
        var scene: String = s.state.voice
        for i in s._clips.get(scene,[]).size():
            var cue := "%s_%d" % [scene,i]
            if s.listens_for(cue):
                s.act("heard:"+cue)
        s.act("hangup")
    elif s.ringing == "beige":
        s.act("beige")
        if s.state.get("chapter",1) > 1:
            var scene: String = s.state.voice
            var last: String = "%s_%d" % [scene,s._clips.get(scene,[]).size()-1]
            if s.listens_for(last): s.act("heard:"+last)
        s.act("hangup")

static func opening(s, bus := "call", medic := "crew", relay := "patrol") -> void:
    acts(s, ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file"])
    until(s,960)
    receive(s)
    if bus == "call":
        acts(s,["dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"])
    elif bus == "patrol":
        acts(s,["map","pin:Cider","radio:155.7","intercept"])
    until(s,1320)
    receive(s)
    if medic == "crew":
        acts(s,["radio:154.3","fire_run"])
    elif medic == "clinic":
        until(s,Campaign.VAN)
        acts(s,["beige","motel_clinic","hangup"])
    elif medic == "medic":
        acts(s,["dial:3103","medic_go","hangup"])
    until(s,1890)
    receive(s)
    if relay in ["patrol","crew"]:
        acts(s,["radio:154.3","relay_guide","photo","approach:orchard"])
    if relay == "patrol":
        acts(s,["radio:155.7","relay_police"])
    elif relay == "crew":
        acts(s,["radio:154.3","relay_fire"])
    elif relay == "blackout":
        s.act("breaker")
    until(s,2430)

static func command(s, id: String, action: String) -> bool:
    for route in s.book[id].choices:
        if route.id != action:
            continue
        var radio: bool = "." in route.via
        if not radio and s.ringing == "beige":
            receive(s)
        s.act(("radio:" if radio else "dial:") + route.via)
        var menu: Dictionary = s.options("radio:" + route.via if radio else "call")
        var code := "order:" + id + ":" + action
        var available := menu.has(code)
        if available:
            s.act(code)
        if not radio:
            s.act("hangup")
        return available
    match action:
        "carrier":
            if s.state.flags.get("dark_pair" if id=="tower" else "final_dark",false):
                s.act("patch:1:3")
            else:
                s.act("patch:5:3")
        "off", "on":
            if s.power != (action == "on"):
                s.act("breaker")
        "hold","open","readback":
            s.tick(3.0)
            s.act("peephole")
            s.act("door")
            if not s.options("door").has(action):
                return false
            s.act(action)
        _:
            s.act(action)
    return true

static func respond(s, id: String, actions: Array) -> void:
    until(s,s.book[id].at)
    receive(s)
    for action in actions:
        command(s,id,action)

static func route(s, until_id := "", overrides := {}) -> void:
    for id in s.book:
        if id == until_id:
            until(s,s.book[id].at)
            return
        if s.book[id].at < s.time:
            continue
        respond(s,id,overrides.get(id, BEST[id]))
    until(s,Campaign.FINISH)
