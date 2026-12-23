class_name Craft
extends RefCounted
## One ship. Plain state; behaviour lives in SectorSim (player) and PilotAI (everyone else).

var id := 0
var name := ""
var team := ""
var is_player := false
var kit := "fleet:mender"          ## model id for the view
var heavy := false
var scale := 1.0
var color := Color.WHITE

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var a := 0.0                       ## heading in radians, 0 = +x, y down
var r := 18.0
var hull := 100.0
var max_hull := 100.0
var dead := false
var thrust := 0.0                  ## 0..1, drives engine art and sound
var bank := 0.0                    ## smoothed turn rate, drives the roll in the view
var hit_at := -10.0
var born := 0.0
var spin := 0.0                    ## tumbling after a knock, radians per second
var stun := 0.0                    ## seconds left without controls (static pulse, stamp)

# --- flight and weapons
var max_speed := 200.0
var accel := 100.0
var turn := 2.5
var damage := 5.0
var cd := 0.0
var cycle := 1.0

# --- player only
var fuel := 100.0
var max_fuel := 100.0
var burn := 1.0
var coast_drag := 0.999
var fire_interval := 0.25
var cooling := 10.0
var heat := 0.0
var heat_per_shot := 14.0
var jammed := false
var missile_cd := 0.0
var missile_damage := 1.0
var shield := 0.0
var max_shield := 0.0
var shield_rate := 2.0
var cloak_chance := 0.0
var veil := 0.0                    ## 0..1 how faded the ship is
var trace_t := 0.0                 ## seconds of fading left after a fold
var repair := 0.0
var pickup := 27.0
var salvage := 1.0
var radar := 1.0
var hurt_at := -1000.0
var invuln := 0.0
var fold_t := 0.0                  ## seconds left in a fold dash
var fold_cd := 0.0
var quiet := 0.0                   ## seconds since last thrust or shot
var modules := {}
var scramble := 0.0                ## seconds of reversed controls after touching a blot

# --- NPC mind
var mind := "collector"
var archetype := "grunt"
var angry := false                 ## hostile to the player
var provoked := false
var grudge: Craft = null           ## ship to retaliate against
var grudge_t := 0.0
var target: Craft = null
var think_t := 0.0
var roam := Vector2.INF
var roam_t := 0.0
var cargo: LooseFile = null
var greeted := false
var inspected := 0.0
# skirmisher
var phase := ""
var phase_t := 0.0
var side := 0
var cornered := false                ## has already broken off once while badly hurt
var volley := 0
# burning glass
var beam_state := "idle"           ## idle, charging, firing, recover
var beam_t := 0.0
var beam_wait := 1.0
var beam_mark: Craft = null
# clip drones
var guard: LooseFile = null
var orbit := 0.0
var orbit_r := 38.0
var orbit_v := 1.1
# racers and couriers
var course := 0
var lap := 0
var skill := 1.0
# bosses
var boss := ""                     ## "", "blot", "crane", "shredder"
var stage := 0
var timer := 0.0
var timer2 := 0.0
var shielded := false
var champion := false


func speed() -> float:
	return vel.length()


func facing() -> Vector2:
	return Vector2(cos(a), sin(a))


func health() -> float:
	return clampf(hull / maxf(1.0, max_hull), 0.0, 1.0)
