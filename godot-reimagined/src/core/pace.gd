class_name Pace
extends Node
## Keeps flights smooth on slower screens: when frames keep arriving late, the 3D picture is
## drawn a little smaller. Windows, text and radar always stay at full resolution. If a smaller
## picture turns out not to help, the processor is the limit and the picture goes back up.

const WINDOW := 1.5                    ## seconds measured before each decision
const STEP := 0.88
const FLOOR := 0.58

var watching := false:                 ## true only while a sector is being flown
	set(on):
		watching = on
		_restart()
var scale := 1.0                       ## share of the preset's own resolution
var fps := 0.0
var _t0 := 0
var _n := 0
var _before := 0.0                     ## frame rate at the last reduction
var _settled := false


var _asked := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_asked = _wishes()
	Options.changed.connect(_options)


func _exit_tree() -> void:
	if Options.changed.is_connected(_options): Options.changed.disconnect(_options)


func _wishes() -> Array:
	return [Options.quality(), Options.get_v("steady"), Options.get_v("fps")]


## A new preset or a new wish starts the search again.
func _options() -> void:
	if _wishes() != _asked:
		_asked = _wishes()
		reset()


func _restart() -> void:
	_t0 = Time.get_ticks_usec()
	_n = 0


## Frames per second worth fighting for: the player's cap, at most sixty.
static func goal() -> float:
	var cap := int(Options.get_v("fps"))
	return minf(60.0, float(cap)) if cap > 0 else 60.0


func _process(_dt: float) -> void:
	if not watching or get_tree().paused:
		_restart()
		return
	_n += 1
	var t := (Time.get_ticks_usec() - _t0) / 1e6
	if t < WINDOW:
		return
	fps = _n / t
	_restart()
	judge(fps)


## Decides from one measured window. Kept apart from the clock so it can be tested.
func judge(rate: float) -> void:
	if _settled or not Options.get_v("steady"):
		return
	if _before > 0.0 and rate < _before * 1.04:
		scale = minf(1.0, scale / STEP)  # the last step bought nothing
		_settled = true
		Options.view_scale(scale)
		return
	_before = 0.0
	if rate < goal() * 0.90:
		if scale * STEP < FLOOR:
			_settled = true
			return
		_before = rate
		scale *= STEP
		Options.view_scale(scale)


func reset() -> void:
	scale = 1.0
	_before = 0.0
	_settled = false
	_restart()
	Options.view_scale(1.0)
