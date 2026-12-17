class_name LabTreeLines
extends Control

var connections: Array[Dictionary] = []

func set_connections(new_conns: Array[Dictionary]) -> void:
	connections = new_conns
	queue_redraw()

func _draw() -> void:
	for c in connections:
		draw_polyline(c["points"], c["color"], 4.0, true)
