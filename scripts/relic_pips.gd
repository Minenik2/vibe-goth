class_name RelicPips
extends Control
## Small custom-drawn row of diamond pips showing collected relics.

var total := 5
var filled := 0
var accent := Color(0.96, 0.24, 0.22)
var gold := Color(0.85, 0.68, 0.46)
var idle := Color(0.72, 0.62, 0.58, 0.5)


func _ready() -> void:
	custom_minimum_size = Vector2(28 * total + 4, 26)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_progress(count: int) -> void:
	filled = count
	queue_redraw()


func _draw() -> void:
	for i in range(total):
		var c := Vector2(14.0 + float(i) * 28.0, size.y * 0.5)
		var r := 6.5
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		if i < filled:
			# Soft halo, bright gem, inner highlight.
			var big := 10.0
			var halo := PackedVector2Array([c + Vector2(0, -big), c + Vector2(big, 0), c + Vector2(0, big), c + Vector2(-big, 0)])
			draw_colored_polygon(halo, Color(accent.r, accent.g, accent.b, 0.22))
			draw_colored_polygon(pts, accent)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 0.62, 0.48, 0.95), 1.4, true)
			draw_circle(c + Vector2(-1.5, -1.5), 1.6, Color(1.0, 0.88, 0.76, 0.85))
		else:
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), idle, 1.3, true)
			draw_circle(c, 1.4, Color(idle.r, idle.g, idle.b, 0.55))
		# Tiny connecting line between pips.
		if i < total - 1:
			draw_line(c + Vector2(r + 3.0, 0), c + Vector2(28.0 - r - 3.0, 0), Color(gold.r, gold.g, gold.b, 0.20), 1.0, true)
