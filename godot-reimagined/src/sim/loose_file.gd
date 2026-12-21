class_name LooseFile
extends RefCounted
## A lost file drifting through the sector.

var id := 0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var r := 22.0
var kind := 0                      ## index into ThingKit.FILES
var value := 10.0
var hp := 25.0
var blotted := false
var blot_hp := 18.0
var spin := 0.0
var drift_t := 2.0
var carrier: Craft = null
var safe_until := -1.0             ## freshly dropped files cannot be shot for a moment
var hit_at := -10.0
var spread_t := 0.0
