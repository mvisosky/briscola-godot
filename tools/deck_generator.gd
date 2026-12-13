extends Node
## Ahead-of-time programmatic deck PNG generator.
## Run with GUI renderer (not --headless) so 8x MSAA SubViewport renders cleanly:
##   Godot_v4.7.2-stable_win64_console.exe --path f:\Projects\briscola-godot res://tools/deck_generator.tscn

const CARD_PAD := 8
const CARD_TEX_W := 240 + CARD_PAD * 2
const CARD_TEX_H := 400 + CARD_PAD * 2

@onready var vp: SubViewport = $SubViewport
@onready var painter: DeckPainter = $SubViewport/DeckPainter


func _ready() -> void:
	call_deferred("_generate_all")


func _capture_vp(w: int, h: int, p_mode: int, style_id: String, card_id: int = 1, suit_id: int = 1, pad: int = 0) -> Image:
	# Render at 3x resolution with optional transparent border and Lanczos-downsample for crisp anti-aliasing.
	var ss: int = 3
	if vp.size != Vector2i(w * ss, h * ss):
		vp.size = Vector2i(w * ss, h * ss)
	painter.scale = Vector2(ss, ss)
	painter.position = Vector2(float(pad * ss), float(pad * ss))
	painter.request_render(p_mode, style_id, card_id, suit_id)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	return img


func _generate_all() -> void:
	var t0: int = Time.get_ticks_msec()
	var all_styles := DeckPainterSuits.get_all_styles()
	var styles: Array[Dictionary] = []
	for s in all_styles:
		if not bool(s.get("prebuilt", false)):
			styles.append(s)

	# App icon (256x256)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets"))
	var icon_img: Image = await _capture_vp(256, 256, DeckPainter.Mode.APP_ICON, "classico")
	icon_img.save_png(ProjectSettings.globalize_path("res://assets/icon.png"))

	# Preview contact sheet: rows x 8 sample cards (Back, 1 Denari, 3 Coppe, 5 Spade, 7 Bastoni, Fante Denari, Cavallo Spade, Re Coppe)
	var sample_cards := [0, Cards.id(2, 1), Cards.id(1, 3), Cards.id(3, 5), Cards.id(4, 7), Cards.id(2, 8), Cards.id(3, 9), Cards.id(1, 10)]
	var per_page: int = 6
	var pages: Array[Image] = []
	var page_cnt: int = ceili(float(styles.size()) / float(per_page))
	for p_i in range(page_cnt):
		var rows_in_page: int = mini(per_page, styles.size() - p_i * per_page)
		var sh := Image.create(8 * 240 + 9 * 16, rows_in_page * 400 + (rows_in_page + 1) * 16, false, Image.FORMAT_RGBA8)
		sh.fill(Color(0.05, 0.20, 0.11))
		pages.append(sh)

	for row_idx in range(styles.size()):
		var sid: String = styles[row_idx]["id"]
		var page_idx: int = int(row_idx / per_page)
		var local_row: int = row_idx % per_page
		var sheet := pages[page_idx]
		var dir_path: String = "res://assets/decks/%s" % sid
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))

		var back_img: Image = await _capture_vp(CARD_TEX_W, CARD_TEX_H, DeckPainter.Mode.CARD_BACK, sid, 1, 1, CARD_PAD)
		back_img.save_png(ProjectSettings.globalize_path("%s/back.png" % dir_path))
		sheet.blit_rect(back_img, Rect2i(CARD_PAD, CARD_PAD, 240, 400), Vector2i(16, 16 + local_row * 416))

		for c in range(1, 41):
			var face_img: Image = await _capture_vp(CARD_TEX_W, CARD_TEX_H, DeckPainter.Mode.CARD_FACE, sid, c, 1, CARD_PAD)
			face_img.save_png(ProjectSettings.globalize_path("%s/card_%02d.png" % [dir_path, c]))
			var col_idx: int = sample_cards.find(c)
			if col_idx >= 1:
				sheet.blit_rect(face_img, Rect2i(CARD_PAD, CARD_PAD, 240, 400), Vector2i(16 + col_idx * 256, 16 + local_row * 416))

		for s in range(1, 5):
			var suit_img: Image = await _capture_vp(128, 128, DeckPainter.Mode.SUIT_ICON, sid, 1, s)
			suit_img.save_png(ProjectSettings.globalize_path("%s/suit_%d.png" % [dir_path, s]))

		print("Generated deck '%s' (%d/%d)" % [sid, row_idx + 1, styles.size()])

	var scratch_dir := "C:/Users/markv/.gemini/antigravity/brain/b50dd358-43ca-45cf-847d-e7712f00c108/scratch"
	DirAccess.make_dir_recursive_absolute(scratch_dir)
	for p_i in range(pages.size()):
		pages[p_i].save_png("%s/decks_preview_%d.png" % [scratch_dir, p_i + 1])
	var ms: int = Time.get_ticks_msec() - t0
	print("All decks + icon generated in %d ms" % ms)
	get_tree().quit(0)
