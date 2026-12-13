extends Node
## Responsive virtual-resolution layout metrics for Desktop, Tablet, and Phone.
## Virtual playfield is 1280x800 centered inside the expanded viewport.

signal layout_changed

const VW := 1280.0
const VH := 800.0

var is_mobile: bool = false
var simulated_device: String = "" # "", "desktop", "tablet", "phone"

var viewport_size: Vector2 = Vector2(VW, VH)
var playfield_offset: Vector2 = Vector2.ZERO
var left: float = 0.0
var top: float = 0.0
var right: float = VW
var bottom: float = VH
var extra_x: float = 0.0
var phone_factor: float = 0.0


func _ready() -> void:
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--simulate-device="):
			set_simulated_device(arg.substr("--simulate-device=".length()))
	get_tree().root.size_changed.connect(recompute)
	recompute()


func set_simulated_device(dev: String) -> void:
	simulated_device = dev.to_lower()
	if simulated_device == "phone" or simulated_device == "tablet":
		is_mobile = true
	elif simulated_device == "desktop":
		is_mobile = false
	recompute()


func recompute() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	viewport_size = vp.get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(VW, VH)

	playfield_offset = (viewport_size - Vector2(VW, VH)) * 0.5
	left = -playfield_offset.x
	top = -playfield_offset.y
	right = VW + playfield_offset.x
	bottom = VH + playfield_offset.y

	if simulated_device == "phone":
		is_mobile = true
		phone_factor = 1.0
		extra_x = minf(180.0, maxf(0.0, -left))
		if extra_x < 10.0:
			extra_x = 100.0
	elif simulated_device == "tablet":
		is_mobile = true
		phone_factor = 0.0
		extra_x = minf(180.0, maxf(0.0, -left))
	elif simulated_device == "desktop":
		is_mobile = false
		phone_factor = 0.0
		extra_x = 0.0
	elif is_mobile:
		var win_sz := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var scale_f: float = minf(win_sz.x / VW, win_sz.y / VH)
		if safe.size.x > 0.0 and safe.size.y > 0.0 and scale_f > 0.0:
			var sx: float = safe.position.x / win_sz.x * viewport_size.x
			var sy: float = safe.position.y / win_sz.y * viewport_size.y
			var sw: float = safe.size.x / win_sz.x * viewport_size.x
			var sh: float = safe.size.y / win_sz.y * viewport_size.y
			left = sx - playfield_offset.x
			top = sy - playfield_offset.y
			right = sx + sw - playfield_offset.x
			bottom = sy + sh - playfield_offset.y
		extra_x = clampf(-left, 0.0, 180.0)
		var dpi: float = float(DisplayServer.screen_get_dpi())
		if dpi <= 0.0:
			dpi = 160.0
		var short_px: float = minf(win_sz.x, win_sz.y)
		var short_dp: float = short_px * 160.0 / maxf(120.0, dpi)
		phone_factor = clampf((600.0 - short_dp) / 150.0, 0.0, 1.0)
	else:
		extra_x = 0.0
		phone_factor = 0.0

	layout_changed.emit()


func to_playfield(global_vp_pos: Vector2) -> Vector2:
	return global_vp_pos - playfield_offset
