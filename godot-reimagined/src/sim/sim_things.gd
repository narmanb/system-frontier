class_name SimThings
extends RefCounted
## Small simulation records.

class Shot:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var life := 1.0
	var team := ""
	var damage := 1.0
	var owner: Craft = null
	var kind := "staple"           ## staple, punch, stamp, npc, dart, glob, feather, sentry
	var color := Color.WHITE
	var r := 4.0
	var target: Craft = null
	var from_player := false
	var age := 0.0


class Beam:
	var owner: Craft = null
	var team := ""
	var life := 1.0
	var damage := 10.0
	var width := 10.0
	var length := 980.0
	var a := Vector2.ZERO
	var b := Vector2.ZERO


class Hazard:
	var id := 0
	var kind := "sentry"           ## sentry, cloud, rock, mine
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var r := 28.0
	var hp := 40.0
	var a := 0.0
	var spin := 0.0
	var cd := 0.0
	var bump := 0.0
	var life := INF
	var hit_at := -10.0
	var born := 0.0


class Pickup:
	var id := 0
	var kind := "star"             ## star, fuel, tape, darts, alloy, circuits, data, disk
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var r := 12.0
	var amount := 1.0
	var life := INF
	var spin := 0.0


class Marker:
	## Something a mission placed: a pod, relay, ring, survey signature, memory block, hole...
	var id := 0
	var kind := ""
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var r := 40.0
	var index := 0
	var progress := 0.0
	var need := 1.0
	var done := false
	var active := true
	var hidden := false
	var label := ""
	var angle := 0.0
	var follow := false
