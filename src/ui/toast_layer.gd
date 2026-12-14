class_name ToastLayer
extends Node2D
## Floating rising and fading table messages (e.g. "Briscola: Coppe", "You take the trick +14").

var _toasts: Array[Dictionary] = []


func push_toast(text: String, pos: Vector2, color: Color = Color(0.96, 0.82, 0.42)) -> void:
	_toasts.append({ "text": text, "pos": pos, "t": 0.0, "color": color })
	queue_redraw()


func step(sdt: float) -> void:
	if _toasts.is_empty():
		return
	for i in range(_toasts.size() - 1, -1, -1):
		_toasts[i]["t"] = float(_toasts[i]["t"]) + sdt
		if float(_toasts[i]["t"]) > 1.8:
			_toasts.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var sz: int = int(roundf(30.0 + 8.0 * LayoutMetrics.phone_factor))
	for t_item in _toasts:
		var t_val: float = float(t_item["t"])
		var a: float = 1.0
		if t_val < 0.2:
			a = t_val / 0.2
		elif t_val > 1.3:
			a = maxf(0.0, 1.0 - (t_val - 1.3) / 0.5)
		var c: Color = t_item["color"]
		var col := Color(c.r, c.g, c.b, a)
		var pos: Vector2 = t_item["pos"]
		var draw_sz: int = sz
		if LayoutMetrics.is_portrait:
			# Narrow screen: shrink long messages instead of letting them run off both edges.
			draw_sz = DrawUtils.fit_font_size(font, String(t_item["text"]), sz, LayoutMetrics.width - 36.0, 22)
		DrawUtils.draw_text_centered(self, font, draw_sz, String(t_item["text"]), Rect2(pos.x - 500, pos.y - t_val * 18.0, 1000, 48), col, true)
