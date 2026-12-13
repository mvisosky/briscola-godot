class_name StyledPanel
extends Control
## Rounded dark-emerald panel with antique-gold border matching Briscola's table aesthetic.

@export var bg_alpha: float = 0.78
@export var corner_radius: float = 12.0
@export var border_width: float = 2.0


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	DrawUtils.draw_round_rect_fill(self, r, corner_radius, Color(0.03, 0.08, 0.05, bg_alpha))
	DrawUtils.draw_round_rect_line(self, r, corner_radius, Color(0.86, 0.68, 0.28, 0.85), border_width)
