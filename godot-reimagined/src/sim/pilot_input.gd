class_name PilotInput
extends RefCounted
## What the pilot (person, navigator or test bot) asks of the ship for one tick.

var aim := NAN          ## wanted heading in radians, or NAN to use `turn`
var turn := 0.0         ## -1..1 rotation when `aim` is not set
var thrust := 0.0       ## 0..1
var fire := false
var dart := false
var fold := false
var thrusters := true   ## false: Easy flying, the ship trims drift and catches spins itself
var assist := 0.0       ## aim assist cone in radians


func clear() -> void:
	aim = NAN
	turn = 0.0
	thrust = 0.0
	fire = false
	dart = false
	fold = false
	thrusters = true
