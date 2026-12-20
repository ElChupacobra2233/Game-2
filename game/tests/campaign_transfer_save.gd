extends RefCounted
## Exercise the actual host checkpoint, not just the simulation snapshot.
const Campaign := preload("res://campaign/campaign.gd")
const Fixture := preload("res://tests/campaign_fixture.gd")
var game
var checks := 0
var failures := 0

func check(ok:bool, label:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(label)

func briefing(number:int, lost:bool) -> Array:
	var scenes := ["c%d_transfer" % number]
	if number==2 and lost: scenes.append("c2_transfer_loss")
	var expected := []
	for scene in scenes:
		var lines:Array = game.shift._clips[scene]
		for i in lines.size():
			expected.append({"id":"%s_%d" % [scene,i],"speaker":lines[i].speaker,"text":lines[i].text})
	return expected

func restored(expected:Array, snapshot:Dictionary, label:String) -> void:
	check(game.dialogue.dump()==expected,label+" hears only this briefing")
	check(game.hud.intro_timer>0. and game.hud.title.text==game.shift.chapter_title,label+" shows the chapter")
	check(game.items.receiver=="" and game.items.number=="" and game.modal=="",label+" clears the phone")
	check(not game.standing_by,label+" stops standby")
	check(game.shift.dump()==snapshot,label+" keeps the original clock, orders and outcomes")

func at_transfer(number:int, lost:bool) -> void:
	var label := "Ch. %d, Tess %s" % [number,"lost" if lost else "saved"]
	var expected := briefing(number,lost)
	var retry:Dictionary = game.record.read("campaign_checkpoint")
	var auto:Dictionary = game.record.read("campaign_auto")
	check(game.shift.time==Campaign.TRANSITIONS[number-1] and game.shift.chapter==number,label+" transition")
	check(game.dialogue.queue.slice(-expected.size())==expected,label+" live briefing")
	check(retry.queue==expected and auto.queue==expected,label+" persists the transfer in both slots")
	check(auto.retry==retry,label+" embedded retry agrees with the file")
	game._title()
	game._command("campaign_menu")
	game._command("campaign_continue")
	restored(expected,auto.shift,label+" Continue")
	game.shift.tick(.75)
	game._load_slot("checkpoint")
	restored(expected,retry.shift,label+" Retry")
	# Saves from before transfer recovery contain no queue at all here.
	var legacy := auto.duplicate(true)
	legacy.queue=[]
	legacy.retry.queue=[]
	game.begin(legacy)
	restored(expected,auto.shift,label+" legacy Continue")
	game._load_slot("checkpoint")
	restored(expected,retry.shift,label+" legacy retry")
	# A manual save on the same clock edge must keep its own position.
	game.dialogue.tick(.1)
	game.dialogue.skip()
	game.dialogue.tick(.25)
	var current:Dictionary = game.dialogue.current.duplicate()
	check(current.get("id")==expected[1].id,label+" second sentence")
	check(game._save("manual"),label+" manual save")
	game._load_slot("manual")
	var before:int = game.items.log.size()
	game.dialogue.tick(.1)
	check(game.dialogue.current==current and game.items.log.size()==before,label+" uninterrupted voice log")
	game.dialogue.clear()
	game._save("auto")
	game._load_slot("auto")
	check(not game.dialogue.busy(),label+" dismissed speech stays dismissed")

func run(host) -> bool:
	game=host
	game.begin({},true)
	Fixture.opening(game.shift)
	at_transfer(2,false)
	game.begin({},true)
	for number in range(2,7):
		Fixture.until(game.shift,Campaign.TRANSITIONS[number-1]-.125)
		game.dialogue.clear()
		game.items.receiver="beige"
		game.items.number="0009"
		game.shift.act("dial:0009")
		game.dialogue.enqueue("handover_0","Kit","Earlier call")
		game.standing_by=true
		game.shift.tick(.125)
		at_transfer(number,true)
		# No transfer should stick to the next ordinary emergency.
		game.dialogue.enqueue("handover_0","Kit","Earlier call")
		for incident in game.shift.book.values():
			if incident.at>game.shift.time:
				Fixture.until(game.shift,incident.at)
				break
		check(game.record.read("campaign_checkpoint").queue.is_empty(),"Ch. %d next ring stays clean" % number)
	print("Chapter transfer saves: ",checks," checks, ",failures," failures")
	return failures==0
