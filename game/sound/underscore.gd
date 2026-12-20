extends RefCounted
## Weather and conversation own most of the night. Play a short phrase when
## the player can actually hear it, then give the room back several minutes.
## Time here is real playing time. Skipping the clock won't queue old cues.

const BANK := "res://sound/campaign/score/%s.ogg"
const ENDINGS := [
	"long_book", "staffed", "chorus", "county_line", "relief", "low_count", "lost_station"
]

var chapter := 0
var ending := ""
var _revision := 0
var _pending := ""
var _pending_delay := 0.0
var _pending_revision := 0.0
var _revision_wait := 0.0
var _risk := false
var _risk_wait := 0.0
var _risk_until := 0.0
var _risk_index := 0
var _trace_wait := 0.0
var _trace_index := 0
var _quiet := 0.0
var _score := AudioStreamPlayer.new()
var _accent := AudioStreamPlayer.new()
var _gain := 0.0

func setup(host: Node, bus: StringName) -> void:
	_score.name = "NightScore"
	_accent.name = "Rewritten"
	for player in [_score, _accent]:
		player.bus = bus
		player.volume_db = -80.0
		host.add_child(player)

func reset() -> void:
	_score.stop()
	_accent.stop()
	_score.stream = null
	_accent.stream = null
	chapter = 0
	ending = ""
	_revision = 0
	_pending = ""
	_pending_revision = 0.0
	_revision_wait = 0.0
	_risk = false
	_risk_wait = 0.0
	_risk_until = 0.0
	_risk_index = 0
	_trace_index = 0
	_quiet = 0.0
	_gain = 0.0

func sync(state: Dictionary) -> void:
	var next := int(state.get("chapter", 1))
	if not state.get("campaign", false) or state.get("title", false) or next < 2 or next > 6:
		if chapter != 0:
			reset()
		return
	var edits := int(state.get("revisions", 0))
	if next < chapter or edits < _revision:
		reset()
	if next != chapter:
		chapter = next
		_revision = edits
		_pending = "c%d" % chapter
		_pending_delay = 12.0 if chapter == 5 else 2.6
		_pending_revision = 0.0
		_revision_wait = 0.0
		_risk = false
		_risk_until = 0.0
		_risk_wait = 54.0
		_trace_wait = 184.0
		_trace_index = (chapter + edits) % 5
		_quiet = 0.0
	var resolution := str(state.get("ending_id", ""))
	if resolution in ENDINGS and resolution != ending:
		ending = resolution
		_pending = "ending_" + ending
		_pending_delay = 1.65
		_pending_revision = 0.0
		_risk_until = 0.0
		_quiet = 0.0
	if ending != "":
		return
	if edits > _revision:
		_revision = edits
		_pending_revision = 8.0 if chapter != 5 and _revision_wait <= 0.0 else 0.0
	var danger := float(state.get("danger", 0.0))
	if danger >= 0.64 and not _risk:
		_risk = true
		if chapter != 5 and _risk_wait <= 0.0:
			_risk_until = 18.0
	# The operator alone may contribute up to 0.40 even after the call clears.
	elif danger < 0.45:
		_risk = false
		_risk_until = 0.0

func _play(player: AudioStreamPlayer, cue: String, gain: float) -> void:
	var path := BANK % cue
	if not ResourceLoader.exists(path):
		push_warning("No score cue " + cue)
		return
	player.stream = load(path)
	player.volume_linear = gain
	player.play()
	if player == _score:
		_gain = gain
		# Unequal rests prevent a recognizable loop on long investigations.
		_trace_wait = 166.0 + float((chapter * 39 + _trace_index * 47 + _revision * 17) % 107)

func tick(delta: float, occupied: bool) -> void:
	if chapter == 0:
		return
	_quiet = 0.0 if occupied else _quiet + delta
	_pending_revision = maxf(_pending_revision - delta, 0.0)
	_revision_wait = maxf(_revision_wait - delta, 0.0)
	_risk_wait = maxf(_risk_wait - delta, 0.0)
	_risk_until = maxf(_risk_until - delta, 0.0)
	_trace_wait = maxf(_trace_wait - delta, 0.0)
	if _score.playing:
		# Clear the previous chapter before the next cue enters.
		var fade := _pending != ""
		var target := 0.0 if fade else _gain * (0.11 if occupied else 1.0)
		var rate := 4.0 if fade else (12.0 if occupied else 0.73)
		_score.volume_linear = lerpf(_score.volume_linear, target, 1.0 - exp(-rate * delta))
		if fade and _score.volume_linear < 0.002:
			_score.stop()
	if _accent.playing:
		_accent.volume_linear = move_toward(_accent.volume_linear, 0.008 if occupied else 0.084, delta * 1.35)
	if occupied:
		return
	if _pending != "":
		if _quiet >= _pending_delay and not _score.playing:
			_play(_score, _pending, 0.42 if ending != "" else 0.265)
			_pending = ""
		return
	if ending != "":
		return
	if _score.playing or _accent.playing or _quiet < 3.5:
		return
	# The changed line is the evidence. Give edits and emergency cues room
	# to pass without a musical confirmation after each intervention.
	if _pending_revision > 0.:
		_pending_revision = 0.0
		_revision_wait = 218.
		_risk_until = 0.
		_play(_accent, "revision%d" % (_revision % 3), 0.084)
		return
	if _risk_until > 0.0:
		_risk_wait = 213.0
		_risk_until = 0.0
		_risk_index = (_risk_index + 1) % 3
		_play(_score, "risk%d" % _risk_index, 0.15)
	elif _trace_wait <= 0.0 and chapter != 5 and _revision > 0 and _quiet >= 11.0:
		_trace_index = (_trace_index + 2) % 5
		_play(_score, "trace%d" % _trace_index, 0.112)
