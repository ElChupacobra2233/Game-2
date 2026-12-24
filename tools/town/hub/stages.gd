extends RefCounted
## Moments of the night for view.gd and the test: what the story's state says.
const NAMES := {"owen":["Owen Marr","School","00:44"],"alice":["Alice Dunn","West Bench","00:59"],"ora":["Ora Bell","Pine Rest","01:21"],
	"sol":["Sol Levin","Packing sheds","01:21"],"dell":["Dell Haskins","Sheriff, cell 2","01:52"],"lyle":["Lyle Fitch","Kit's lane","02:14"]}
const ORDER := ["owen","alice","ora","sol","dell","lyle"]

static func night(count: int, more := {}) -> Dictionary:
	var state := {"beat":"free","sheet_date":true,"sheet":[],"handed":false,"guests":ORDER.slice(0,count),"speaker_gone":count>=4,
		"cable":count>=5,"pipe_fixed":true,"finale":"","speaker":false,"flags":{},"torch":true,"radio":true}
	for id in ORDER.slice(0,count):
		state.sheet.append({"name":NAMES[id][0],"from":NAMES[id][1],"time":NAMES[id][2]})
	state.merge(more,true)
	return state

static func of(title: String) -> Dictionary:
	match title:
		"none": return {}
		"start": return night(0,{"sheet_date":false,"torch":false,"radio":false,"pipe_fixed":false})
		"home": return night(0)
		"owen": return night(1)
		"alice": return night(2)
		"ora": return night(3)
		"sol": return night(4)
		"dell": return night(5)
		"lyle": return night(6)
		"without": return without(["owen","dell"],night(4))
		"without_all": return without(["owen","dell"],night(6))
		"without_dawn": return without(["owen","lyle"],night(6,{"finale":"dawn","handed":true}))
		"inside": return night(6,{"finale":"inside"})
		"names": return night(6,{"finale":"names"})
		"knock": return night(6,{"finale":"knock"})
		"opened": return night(6,{"finale":"opened"})
		"still": return night(6,{"finale":"still"})
		"dawn": return night(6,{"finale":"dawn"})
		"kit": return night(6,{"finale":"kit"})
		"open": return night(6,{"handed":true,"finale":"open"})
		"out": return night(6,{"finale":"out"})
	return {}

## The same night, but these were too late.
static func without(gone: Array, state: Dictionary) -> Dictionary:
	state["lost"] = []
	for id in gone:
		if id not in state.guests: continue
		state.sheet[ORDER.find(id)]["lost"] = true
		state.guests.erase(id)
		state.lost.append(id)
	return state
