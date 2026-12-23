extends SceneTree
## Headless import and dial-plan smoke checks. Run from the game directory.
const PAPER_IDS := ["map", "crossings", "photo", "photo_late", "directory", "archive",
	"roster", "routes", "gates", "pairs", "inquest", "relief",
	"carbon", "carbon_named", "wren", "wren_late", "booth", "sol", "sol_late",
	"timecard", "timecard_late", "duty"]
const PROPS := ["coat_ticket","coat_stub","ticket","typebars","desk_survey","print_marker"]
const UNUSUAL_SIZES := {
	"duty": Vector2i(1100,1390), "print_marker": Vector2i(512,390),
	"timecard": Vector2i(1600, 2400), "timecard_late": Vector2i(1600, 2400),
	"coat_ticket": Vector2i(1100, 640), "coat_stub": Vector2i(1100, 210),
	"ticket": Vector2i(1200, 1800), "typebars": Vector2i(1152, 672)
}

# These are authored observations, independent of the raster generator. Keep the
# complete puzzle readable without colour or a usable picture of the paper.
const FACTS := {
	"duty": ["November 15, 1997", "21:15", "Low road", "22:30", "Vega", "23:25", "relief", "23:47", "Leave one line free.", "0582", "blank on this carbon"],
	"map": ["In blue ballpoint, behind the exchange: a lane down to the river, a small house, the word “me.”", "passes under North Fork", "Desk copy • County survey", "High water • Nov. 16, 1965", "11 / 65", "red pencil rings"],
	"crossings": ["E1   North Fork", "11 ft wide • One lane", "No shoulder", "E2   Main highway", "bell and two lights",
		"fire house marked 2", "co-op on the right", "Upper apron off the west road", "E4   South turn", "Closed by supper.",
		"D2   Service walk", "Six minutes in boots.", "No vehicle access."],
	"timecard": ["Saturday, November 15, 1997", "Night dispatcher", "IN • On duty", "11:47 PM", "OUT • Off duty\nNo punches."],
	"timecard_late": ["Night dispatcher", "IN • On duty\nSAT NOV 15 1997   11:47 PM\nSAT NOV 15 1997   11:56 PM", "OUT • Off duty\nNo punches."],
	"photo": ["Two women", "on the steps", "dark-framed glasses", "apple tree stands to the left of the double doors", "service meter", "two office windows", "utility truck"],
	"photo_late": ["One woman", "double doors are empty", "dark-framed glasses", "apple tree stands to the left of the double doors", "service meter", "two office windows", "utility truck"],
	"carbon": ["00:46", "Fir Bend bunkhouse", "TEST", "No subscriber", "J. Parr"],
	"carbon_named": ["00:46", "Tomas Rios", "Pete Ames", "Wesley Du", "Joe Lim", "Manny Romero", "Glen Yates", "Tomás Ríos", "spelling confirmed"],
	"wren": ["ice machine", "Room 6", "WREN", "rabbit", "threads", "One empty ice bucket"],
	"wren_late": ["ice machine", "Room 6", "WREN", "two ice buckets", "mirror"],
	"booth": ["Mari Peck", "West lot", "read off glass", "Lyle Fitch", "5036", "Bellwether 6", "after supper"],
	"sol": ["Sol Levin", "Ira Cole", "Lower apron", "6550", "4419", "Bea, my sister"],
	"sol_late": ["Sol Levin", "Upper office", "phone", "baby", "6550", "4419"],
	"roster": ["4820   June Han", "6550   Ira Cole", "4419   Bea Levin", "4170   Maris Snow", "5036   Lyle Fitch", "E1", "D3", "H2", "G2", "A4"],
	"routes": ["Kitchen to the north", "Breaker room to the west", "south exit", "stock pens", "Triangle lever • Sand drag", "White diamond lever • Through road",
		"Forest Service Road", "old cemetery", "ford west of camp is unsafe", "Room 6", "ice machine", "6 min east", "4 min west", "4 min local", "5 min via Ridge if clear"],
	"gates": ["10.5 m   WATCH / AMBER", "11.2 m   SPILL", "01   HOLD", "02   NORTH", "03   MILL", "04   SOUTH", "Ridge Cut shoulder", "Stop freight", "Fir Bend Camp", "Confirm evacuation"],
	"pairs": ["01   DAM", "02   SPUR", "03   GRANGE", "04   EAST", "05   DESK", "06   OLD",
		"01   SHERIFF", "02   FIRE", "03   TOWER", "04   MEDIC", "05   TAPE", "06   SHUNT",
		"Upper dark and lower lit • solid line to source 05 DESK", "Both dark • dashed line to source 01 DAM", "03 TOWER", "through the incident time"],
	"inquest": ["Jean Parr", "SOUTH release at 00:42", "packing floor", "Fir Bend Camp", "bunkhouse", "Six orchard hands", "board fire at 00:51", "spell his twice", "Warning sheet erased"],
	"archive": ["Board No. 2", "00:37", "Water over bottom step. Mains out."],
	"relief": ["time of the first entry", "Board No. 2", "14:06 becomes 1406", "beige phone", "06 OLD to 06 SHUNT", "05 DESK to 05 TAPE"]
}

func ink_density(img: Image, region: Rect2i) -> float:
	var ink := 0
	var samples := 0
	for y in range(region.position.y, region.end.y, 5):
		for x in range(region.position.x, region.end.x, 5):
			var color := img.get_pixel(x, y)
			if maxf(color.r, color.g) < .45: ink += 1
			samples += 1
	return float(ink) / samples

func crossing_ink(img: Image, at: Vector2i, field: bool) -> Color:
	# Sample a small patch across the lane even if a survey tick runs through it.
	var pigment := Color(0,0,0,0)
	for dx in range(-4,5):
		for dy in range(-2,3):
			var point := at + Vector2i(dx,dy)
			if field:
				point = Vector2i(((Vector2(point)+Vector2(1400,325)) / 1.5).round())
			pigment += img.get_pixelv(point)
	return pigment / 45.

func correct_layout(id: String, img: Image) -> bool:
	if img.is_compressed(): img.decompress()
	# Sample the imported texture, independently of the plain-text description.
	if id in ["map","desk_survey"]:
		# The channel turns west below Quarry. Check off-crossing points too
		# so the two maps agree on which bank each orchard lies on.
		for knot in [Vector2i(1507,574),Vector2i(1504,1147),Vector2i(1692,1325),Vector2i(1462,1663),Vector2i(1325,1701)]:
			var channel:=crossing_ink(img,knot,id=="desk_survey")
			if channel.g-channel.r<.047 or channel.b-channel.r<.035: return false
		# All three marked lanes cross water at the same county coordinates.
		# Only the current duty chart has a red closure at Quarry.
		for at in [Vector2i(1520,468),Vector2i(1610,1000),Vector2i(1710,1508)]:
			var bridge := crossing_ink(img,at,id=="desk_survey")
			var field := id=="desk_survey"
			# The field edition shows the spillway gates and concrete piers
			# south of the deck. Look for open water below those structures.
			var downstream := 52 if field and at.y!=1000 else 36
			var river := crossing_ink(img,at+Vector2i(0,downstream),field)
			if river.g-river.r < .047 or river.b < river.r+.025: return false
			if field:
				# The highway stripe crosses Cider, the ridge lane is ochre
				# and the quarry has no stripe. Check the pale lanes as well.
				if at.y==1000 and bridge.r-bridge.g<.17: return false
				if at.y==468 and (bridge.r-bridge.g<.05 or bridge.r-bridge.g>.14): return false
				if at.y==1508 and (bridge.r<.75 or bridge.r-bridge.g>.09): return false
				for offset in [-8,8]:
					var lane:=crossing_ink(img,at+Vector2i(0,offset),true)
					if lane.r<.75 or lane.r-lane.b<.09: return false
				continue
			if id=="map" and at.y==1508:
				if bridge.r-bridge.g < .31: return false
			elif bridge.r < .75 or bridge.r-bridge.b < .09: return false
	if id=="map":
		# The lane, the word and the house are drawn on the finished print. A
		# reprint without them leaves pale paper here.
		for note in [Rect2i(1434,1338,60,14),Rect2i(1506,1298,54,34),Rect2i(1594,1342,58,56)]:
			if ink_density(img,note) < .10: return false
	# The two impressions must be in the same column, with both OUT boxes blank.
	if id in ["timecard","timecard_late"]:
		var first := ink_density(img, Rect2i(116,870,664,242))
		var second := ink_density(img, Rect2i(116,1142,664,242))
		if first < .08 or ink_density(img, Rect2i(820,870,664,242)) > .01: return false
		if ink_density(img, Rect2i(820,1142,664,242)) > .01: return false
		return second > .08 if id=="timecard_late" else second < .01
	if id=="duty":
		# The top four log entries are already present at handover.
		# Personal writing belongs only on the white sheet at the desk.
		for y in [331,406,481,556]:
			if ink_density(img,Rect2i(462,y,372,61)) < .035: return false
		return ink_density(img,Rect2i(111,709,894,539)) < .012
	if id=="print_marker":
		if img.get_pixel(253,193).a>.001: return false
		for corner in [Vector2i(0,0),Vector2i(506,380),Vector2i(0,380),Vector2i(506,0)]:
			if img.get_pixelv(corner).a>.001: return false
	if id=="coat_ticket":
		# Both dates are applied at runtime. No type should underlie either stamp.
		for x in [110,594]:
			if ink_density(img, Rect2i(x,442,395,118)) > .01: return false
	if id=="ticket":
		return ink_density(img, Rect2i(588,104,25,27)) > .95
	if id=="typebars": return bars_in_order(img)
	return true

## Every letter the closing report can type stands alone in the cell where the
## report looks for it. Those with a place of their own on the line prove the order.
func bars_in_order(img: Image) -> bool:
	const Report := preload("res://ui/report.gd")
	if img.is_compressed(): img.decompress()
	var cell := Vector2i(Report.CELL)
	for i in Report.COLUMNS_OF_BARS*7:
		var from := Vector2i(i%Report.COLUMNS_OF_BARS,i/Report.COLUMNS_OF_BARS)*cell
		var top := cell.y
		var low := -1
		for y in cell.y:
			for x in cell.x:
				if img.get_pixelv(from+Vector2i(x,y)).a<.25: continue
				if x<2 or x>cell.x-3 or y<1 or y>cell.y-3: return false
				top = mini(top,y)
				low = maxi(low,y)
		if (low>=0)!=(i<Report.ORDER.length()): return false
		if low<0: continue
		# The line begins three quarters of the way down.
		var letter: String = Report.ORDER[i]
		if letter in ".,_" and top<58 or letter in "’‘'“”\"º°" and low>58: return false
		if (letter in "gjpqyQ_,;()/\\$")!=(low>78): return false
	return true

func _init() -> void:
	var failed := false
	var entries = JSON.parse_string(FileAccess.get_file_as_string("res://art/transcripts.json"))
	if not entries is Dictionary:
		push_error("Missing plain-text copies")
		quit(1)
		return
	for item in PAPER_IDS + PROPS:
		if item in PAPER_IDS and str(entries.get(item, "")).strip_edges().is_empty():
			push_error("Missing accessible text for " + item)
			failed = true
		var tex := load("res://art/" + item + ".png") as Texture2D
		var photo: bool = item.begins_with("photo") or item.begins_with("wren")
		var expected: Vector2i = UNUSUAL_SIZES.get(item, Vector2i(1536,1024) if photo else Vector2i(3000,2000))
		if tex == null or Vector2i(tex.get_size()) != expected:
			push_error("Bad texture or dimensions for " + item)
			failed = true
		elif not tex.get_image().has_mipmaps():
			push_error("Missing mipmaps for " + item)
			failed = true
		elif (item in UNUSUAL_SIZES or item in ["map","desk_survey"]) and not correct_layout(item, tex.get_image()):
			push_error("Incorrect physical print layout for " + item)
			failed = true
	var observations := 0
	for id in FACTS:
		for clue in FACTS[id]:
			observations += 1
			if not str(entries.get(id,"")).contains(clue):
				push_error("Missing plain text on %s: %s" % [id, clue])
				failed = true
	for answer in ["Cider","Ridge Cut","Quarry"]:
		if str(entries.get("crossings","")).contains(answer):
			push_error("The road card bypasses the grid lookup")
			failed = true
	if str(entries.get("relief","")).contains("0037"):
		push_error("The format example reveals the first register entry")
		failed = true
	for prop in ["directory","roster","booth"]:
		if str(entries.get(prop,"")).contains("0188"):
			push_error("The west payphone should be unlisted")
			failed = true
	var shift := FileAccess.get_file_as_string("res://sim/shift.gd")
	for dial in ["2174", "3103", "6211", "0009", "154.3", "155.7", "162.4", "150.9"]:
		if not str(entries.get("directory", "")).contains(dial):
			push_error("Missing accessible directory number " + dial)
			failed = true
		if shift.find('"' + dial + '"') < 0:
			push_error("No matching contact in simulation for " + dial)
			failed = true
	for clue in ["Cider Bridge", "Quarry Bridge", "Ridge Cut", "Pine Rest", "double siren", "Crossing bell", "packing", "six minutes", "one lane"]:
		if not str(entries.get("map", "")).to_lower().contains(clue.to_lower()):
			push_error("Missing accessible map clue " + clue)
			failed = true
	for pair in [["photo","photo_late"],["wren","wren_late"],["sol","sol_late"],["carbon","carbon_named"]]:
		if entries.get(pair[0]) == entries.get(pair[1]):
			push_error("Revised descriptions must be distinct for " + pair[0])
			failed = true
	if str(entries.get("carbon","")).contains("Ríos"):
		push_error("The suppressed register discloses a name before recovery")
		failed = true
	if str(entries.get("timecard","")).contains("11:56"):
		push_error("The initial dispatch card already contains the second punch")
		failed = true
	if not failed:
		print("Loaded %d mipmapped documents and %d prop textures, validated %d accessible clues and eight demo contacts." % [PAPER_IDS.size(), PROPS.size(), observations])
	quit(1 if failed else 0)
