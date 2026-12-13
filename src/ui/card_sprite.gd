class_name CardSprite
extends Node2D
## Visual representation of a single Briscola card with flip squash, hover lift, shadow, and winner glow.

const NATIVE_W := 240.0
const NATIVE_H := 400.0

var card_id: int = 0
var card_width: float = 112.0
var flip: float = 1.0          # 0.0 = face down, 1.0 = face up
var lift: float = 0.0          # 0.0..1.0 hover lift
var show_shadow: bool = true
var glow_color: Color = Color(0, 0, 0, 0)
var dim_alpha: float = 0.0
var pile_team: int = 0         # 0 = not in pile, 1 or 2 = winning team pile
var deck_style_override: String = ""

# Active animation tween state (driven manually so speed multiplier applies cleanly)
var _anim_active: bool = false
var _anim_t: float = 0.0
var _anim_dur: float = 0.35
var _anim_ease: String = "out_cubic"
var _from_pos: Vector2
var _to_pos: Vector2
var _from_rot: float
var _to_rot: float
var _from_flip: float
var _to_flip: float
var _from_w: float
var _to_w: float


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func setup(p_card_id: int, p_pos: Vector2, p_rot: float, p_face_up: bool, p_w: float, p_style: String = "") -> void:
	card_id = p_card_id
	position = p_pos
	rotation = p_rot
	flip = 1.0 if p_face_up else 0.0
	card_width = p_w
	deck_style_override = p_style
	queue_redraw()


func animate_to(target_pos: Vector2, target_rot: float, dur: float, target_face_up: Variant = null, target_w: float = -1.0, easing: String = "out_cubic") -> void:
	_anim_active = true
	_anim_t = 0.0
	_anim_dur = maxf(0.001, dur)
	_anim_ease = easing
	_from_pos = position
	_to_pos = target_pos
	_from_rot = rotation
	_to_rot = target_rot
	_from_flip = flip
	_to_flip = flip if target_face_up == null else (1.0 if bool(target_face_up) else 0.0)
	_from_w = card_width
	_to_w = card_width if target_w <= 0.0 else target_w


func is_animating() -> bool:
	return _anim_active


func step_animation(sdt: float) -> void:
	if not _anim_active:
		return
	_anim_t += sdt
	var p: float = clampf(_anim_t / _anim_dur, 0.0, 1.0)
	var e: float = _ease_val(p, _anim_ease)
	position = _from_pos.lerp(_to_pos, e)
	rotation = lerpf(_from_rot, _to_rot, e)
	flip = lerpf(_from_flip, _to_flip, e)
	card_width = lerpf(_from_w, _to_w, e)
	if p >= 1.0:
		_anim_active = false
	queue_redraw()


static func _ease_val(t: float, kind: String) -> float:
	if kind == "linear":
		return t
	if kind == "in_out_cubic":
		if t < 0.5:
			return 4.0 * t * t * t
		var u: float = 2.0 * t - 2.0
		return 0.5 * u * u * u + 1.0
	var u2: float = t - 1.0
	return u2 * u2 * u2 + 1.0


func _draw() -> void:
	var s: float = card_width / NATIVE_W
	var squash: float = maxf(0.02, absf(2.0 * flip - 1.0))
	var sx: float = s * squash
	var face_up: bool = flip >= 0.5
	var lift_px: float = lift * 26.0
	var tex: Texture2D = DeckManager.get_face(card_id, deck_style_override) if (face_up and card_id > 0) else DeckManager.get_back(deck_style_override)
	if tex == null:
		return

	var hw: float = NATIVE_W * sx * 0.5
	var hh: float = NATIVE_H * s * 0.5
	var card_rect := Rect2(-hw, -hh, hw * 2.0, hh * 2.0)
	var soft_tex: Texture2D = DeckManager.get_soft_card_tex()
	draw_set_transform(Vector2(0.0, -lift_px), 0.0, Vector2.ONE)

	if show_shadow:
		var sh_rect := Rect2(card_rect.position + Vector2(3.0 + lift_px * 0.3, 5.0 + lift_px * 0.6), card_rect.size)
		if soft_tex != null:
			draw_texture_rect(soft_tex, DeckManager.shadow_card_rect(sh_rect), false, Color(0, 0, 0, 0.38 * modulate.a))
		else:
			DrawUtils.draw_round_rect_fill(self, sh_rect, 18.0 * s, Color(0, 0, 0, 0.28 * modulate.a))

	if glow_color.a > 0.01:
		if soft_tex != null:
			draw_texture_rect(soft_tex, DeckManager.shadow_card_rect(card_rect.grow(5.0 * s)), false, Color(glow_color.r, glow_color.g, glow_color.b, glow_color.a * 0.85))
		else:
			DrawUtils.draw_round_rect_line(self, card_rect.grow(4.0), 22.0 * s, glow_color, 5.0)

	draw_texture_rect(tex, DeckManager.padded_card_rect(card_rect), false, Color(1, 1, 1, 1))

	if dim_alpha > 0.01:
		DrawUtils.draw_round_rect_fill(self, card_rect, 18.0 * s, Color(0, 0, 0, dim_alpha))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
