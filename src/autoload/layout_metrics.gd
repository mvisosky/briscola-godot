extends Node
## Responsive virtual-resolution layout metrics for Desktop, Tablet, and Phone.
##
## Desktop & tablet: 1280x800 landscape playfield centered inside the expanded viewport.
## Phone: portrait, on a 720-wide canvas (content scale base 720x1280, expanded vertically).
##
## In both cases the playfield origin is placed so that (640, 400) is the screen centre;
## left / right / top / bottom are the visible (safe-area) bounds in playfield coordinates.
## Portrait layouts anchor to those bounds instead of assuming 0..1280 x 0..800.

signal layout_changed

const VW := 1280.0
const VH := 800.0
const LANDSCAPE_BASE := Vector2i(1280, 800)
const PORTRAIT_BASE := Vector2i(720, 1280)
const PHONE_MAX_DP := 600.0 # short side below this (in dp) is a phone; at or above is a tablet

var is_mobile: bool = false
var is_phone: bool = false
var is_portrait: bool = false
var simulated_device: String = "" # "", "desktop", "tablet", "phone"
var simulated_size: Vector2i = Vector2i.ZERO

var viewport_size: Vector2 = Vector2(VW, VH)
var playfield_offset: Vector2 = Vector2.ZERO
var left: float = 0.0
var top: float = 0.0
var right: float = VW
var bottom: float = VH
var width: float = VW
var height: float = VH
var extra_x: float = 0.0
var phone_factor: float = 0.0

var _real_mobile: bool = false
var _applied_class: int = -1 # -1 = nothing applied yet, 0 = landscape, 1 = portrait
var _recomputing: bool = false


func _ready() -> void:
	_real_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	is_mobile = _real_mobile
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--simulate-size="):
			var parts := arg.substr("--simulate-size=".length()).to_lower().split("x")
			if parts.size() == 2 and int(parts[0]) > 0 and int(parts[1]) > 0:
				simulated_size = Vector2i(int(parts[0]), int(parts[1]))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--simulate-device="):
			simulated_device = arg.substr("--simulate-device=".length()).to_lower()
	if not _real_mobile and (simulated_device == "phone" or simulated_size != Vector2i.ZERO):
		_apply_simulated_window()
	get_tree().root.size_changed.connect(recompute)
	recompute()


func set_simulated_device(dev: String) -> void:
	simulated_device = dev.to_lower()
	recompute()


## Desktop preview only: give the window the simulated device's shape.
func _apply_simulated_window() -> void:
	var win := get_window()
	if win == null:
		return
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
	var sz := simulated_size
	if sz == Vector2i.ZERO:
		var h: int = mini(1170, usable.size.y - 80)
		sz = Vector2i(int(roundf(float(h) * 9.0 / 19.5)), h)
	win.mode = Window.MODE_WINDOWED
	win.size = sz
	win.position = Vector2i(
		usable.position.x + maxi(0, int((usable.size.x - sz.x) / 2)),
		usable.position.y + maxi(32, int((usable.size.y - sz.y) / 2))
	)


func _short_side_dp() -> float:
	var win_sz := Vector2(DisplayServer.window_get_size())
	if win_sz.x <= 0.0 or win_sz.y <= 0.0:
		return 0.0
	var dpi: float = float(DisplayServer.screen_get_dpi())
	if dpi <= 0.0:
		dpi = 160.0
	return minf(win_sz.x, win_sz.y) * 160.0 / maxf(120.0, dpi)


func _classify_device() -> void:
	if simulated_device == "phone":
		is_mobile = true
		is_phone = true
	elif simulated_device == "tablet":
		is_mobile = true
		is_phone = false
	elif simulated_device == "desktop":
		is_mobile = false
		is_phone = false
	elif is_mobile:
		# Keep the previous answer while the window has no valid size yet.
		var dp: float = _short_side_dp()
		if dp > 0.0:
			is_phone = dp < PHONE_MAX_DP
	else:
		is_phone = false
	is_portrait = is_phone


## Phones run portrait on a 720-wide canvas; everything else keeps the 1280x800 landscape canvas.
func _apply_device_class() -> void:
	var want: int = 1 if is_portrait else 0
	if want == _applied_class:
		return
	_applied_class = want
	var root := get_tree().root
	var base: Vector2i = PORTRAIT_BASE if is_portrait else LANDSCAPE_BASE
	if root.content_scale_size != base:
		root.content_scale_size = base
	if _real_mobile:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT if is_portrait else DisplayServer.SCREEN_SENSOR_LANDSCAPE)


## Maps the OS safe area (notch, gesture bar) into playfield coordinates.
## Returns false when the OS has no usable answer yet.
func _apply_safe_area() -> bool:
	var win_sz := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win_sz.x <= 0.0 or win_sz.y <= 0.0 or safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return false
	var sx: float = safe.position.x / win_sz.x * viewport_size.x
	var sy: float = safe.position.y / win_sz.y * viewport_size.y
	var sw: float = safe.size.x / win_sz.x * viewport_size.x
	var sh: float = safe.size.y / win_sz.y * viewport_size.y
	left = sx - playfield_offset.x
	top = sy - playfield_offset.y
	right = sx + sw - playfield_offset.x
	bottom = sy + sh - playfield_offset.y
	return true


func _set_full_bounds() -> void:
	left = -playfield_offset.x
	top = -playfield_offset.y
	right = VW + playfield_offset.x
	bottom = VH + playfield_offset.y


func recompute() -> void:
	if _recomputing:
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return

	# Changing the content scale size re-emits size_changed; the guard swallows that echo.
	_recomputing = true
	_classify_device()
	_apply_device_class()
	_recomputing = false

	viewport_size = vp.get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(PORTRAIT_BASE) if is_portrait else Vector2(VW, VH)

	playfield_offset = (viewport_size - Vector2(VW, VH)) * 0.5
	_set_full_bounds()

	if is_portrait:
		phone_factor = 1.0
		extra_x = 0.0
		if _real_mobile and simulated_device.is_empty():
			# Mid-rotation the OS can report a safe area for the old orientation; ignore nonsense.
			if _apply_safe_area() and (right - left < viewport_size.x * 0.5 or bottom - top < viewport_size.y * 0.5):
				_set_full_bounds()
	elif simulated_device == "tablet":
		is_mobile = true
		phone_factor = 0.0
		extra_x = minf(180.0, maxf(0.0, -left))
	elif simulated_device == "desktop":
		is_mobile = false
		phone_factor = 0.0
		extra_x = 0.0
	elif is_mobile:
		_apply_safe_area()
		extra_x = clampf(-left, 0.0, 180.0)
		phone_factor = clampf((PHONE_MAX_DP - _short_side_dp()) / 150.0, 0.0, 1.0)
	else:
		extra_x = 0.0
		phone_factor = 0.0

	width = right - left
	height = bottom - top
	layout_changed.emit()


func to_playfield(global_vp_pos: Vector2) -> Vector2:
	return global_vp_pos - playfield_offset


## Rect a full-screen dim/backdrop should fill, for a Control placed at (left, top) with the
## safe-area size. In portrait it also covers the notch and gesture-bar strips outside the safe
## area, so they do not stay bright around a modal; elsewhere it is simply the Control's own rect.
func dim_rect(ctrl_size: Vector2) -> Rect2:
	if is_portrait:
		return Rect2(-playfield_offset - Vector2(left, top), viewport_size)
	return Rect2(Vector2.ZERO, ctrl_size)
