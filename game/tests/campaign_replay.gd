extends SceneTree
## Deterministic, interrupted play. One simulation jumps to each next action.
## A second reloads a typed snapshot first, then takes smaller time steps.
## Compare the restored instruments, tapes and exact sequence of signals.
const Campaign = preload("res://campaign/campaign.gd")
const F = preload("res://tests/campaign_fixture.gd")
var a
var b
var trace_a: Array
var trace_b: Array
var random := RandomNumberGenerator.new()
var checks := 0
var errors := 0
var seed_id := 0
var actions := 0
var ends := {}
var changes := 0
var runs := 24

func verify(ok:bool,label:String) -> void:
    checks += 1
    if not ok:
        errors += 1
        if errors<15:
            printerr("FAIL ",seed_id," t=",a.time," ",label)

func _choose(options: Array):
    return options[random.randi_range(0,options.size()-1)]

func _instrument(s) -> Array:
    return [s.time,s.chapter,s.objective,s.ringing,s.incoming_number,s.ending_id,s.horror,s.screen,s.town,s.camera_caption(4)]

func _snapshot() -> void:
    var snapshot:Dictionary=bytes_to_var(var_to_bytes(a.dump()))
    b.restore(snapshot)
    verify(snapshot==b.dump(),"bytes roundtrip")
    verify(_instrument(a)==_instrument(b),"display roundtrip")
    for context in ["call","radio:155.7","radio:154.3","crt","door","patch"]:
        verify(a.options(context)==b.options(context),"menu "+context)
    trace_a.clear()
    trace_b.clear()

func _until(t:float) -> void:
    if a.time>=t:
        return
    _snapshot()
    a.tick(t-a.time)
    while b.time < t and b.ending=="":
        b.tick(minf(random.randf_range(8.33,29.73),t-b.time))
    verify(a.dump()==b.dump(),"stepped timeline")
    verify(_instrument(a)==_instrument(b),"stepped instruments")
    verify(trace_a==trace_b,"voice/effects/checkpoint counts and order")
    for id in a.state.active:
        verify(a.state.records[id]==a._future(id),"stale red tape "+id)
    var routes: Array = a.state.patch.filter(func(v):return v!=0)
    for destination in routes:
        verify(routes.count(destination)==1,"duplicate patch")
    for id in a.state.originals:
        var versions: Array = a.state.originals[id]
        if versions.size()>1:
            verify(versions.count(a.state.records[id])==1,"tape archive "+id)

func _scenario() -> void:
    random.seed=415080+seed_id
    var attentive := seed_id%3==0
    if attentive:
        F.opening(a)
    else:
        F.opening(a,_choose(["none","call","patrol"]),_choose(["none","crew","clinic","medic"]),_choose(["none","patrol","crew","blackout"]))
    for id in a.book:
        _until(a.book[id].at)
        if not attentive and random.randf()<0.2:
            continue
        _until(a.time+random.randf_range(0.0,206.5))
        if a.state.contact!="":
            a.act("hangup")
        if random.randf()<0.9:
            while a.ringing=="red":
                F.receive(a)
        if random.randf()<0.2:
            var cables := random.randi_range(1,6)
            for i in cables:
                a.act("patch:%d:%d" % [random.randi_range(1,6),random.randi_range(1,6)])
                actions+=1
        if random.randf()<0.15:
            a.act("breaker")
        if random.randf()<0.25:
            a.act("telemetry:%d" % random.randi_range(0,3))
        if not a.book[id].choices.is_empty() and random.randf()<0.6:
            var route: Dictionary=_choose(a.book[id].choices)
            F.command(a,id,route.id)
            actions+=1
        if attentive or random.randf()<0.67:
            for action in F.BEST[id]:
                F.command(a,id,action)
                actions+=1
        if random.randf()<0.2:
            a.act("dial:" + _choose(Campaign.ROSTER))
            for command in a.options("call"):
                if command.begins_with("personal:"):
                    a.act(command)
                    break
        if random.randf()<0.12:
            a.act("mailbox")
        elif (seed_id+int(a.time))%3==0 and "followups" in a.options("crt"):
            a.act("followups")
            _snapshot()
            var topics: Array=a.options("crt").keys()
            if topics.size()>1:
                a.act(topics[1])
        _snapshot()
    _until(Campaign.FINISH)
    verify(a.state.results.size()==26 and a.state.records.size()==29,"night resolution")
    verify(not a.ending.is_empty(),"ending")
    changes+=a.state.changed
    ends[a.ending_id]=ends.get(a.ending_id,0)+1

func _watch(s, trace: Array) -> void:
    s.line.connect(func(id,_who,_capt):trace.append(id))
    s.effect.connect(func(id):trace.append(id))
    var shift_ref: WeakRef = weakref(s)
    s.checkpoint.connect(func():trace.append(["checkpoint",shift_ref.get_ref().dump().hash()]))
    s.chapter_changed.connect(func(n,_title):trace.append(n))

func _initialize() -> void:
    a=Campaign.new()
    b=Campaign.new()
    _watch(a,trace_a)
    _watch(b,trace_b)
    var blank: Dictionary=a.dump()
    if "--long" in OS.get_cmdline_user_args():
        runs=192
    for i in runs:
        seed_id=i
        a.restore(blank)
        _scenario()
    print("Campaign replay • %d runs • %d attempts • %d revisions • %d checks • %d failures" % [runs,actions,changes,checks,errors])
    print(ends)
    quit(int(errors>0))
