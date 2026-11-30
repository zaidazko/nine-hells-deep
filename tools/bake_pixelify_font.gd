extends SceneTree

## Pixelify's outlines are not on an exact grid. Freeze the regular face at 10px
## so larger UI sizes are integer copies of the same pixels, not new rasterizations.
## Run: Godot --headless --path . --script res://tools/bake_pixelify_font.gd
const SOURCE := "res://assets/fonts/hud_candidates/pixelifysans/PixelifySans.ttf"
const OUTPUT := "res://assets/fonts/hud_candidates/pixelifysans/pixelify_10"
const SIZE := 10
const ATLAS_WIDTH := 512


func _initialize() -> void:
	var font := FontFile.new()
	assert(font.load_dynamic_font(SOURCE) == OK)
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.hinting = TextServer.HINTING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.oversampling = 1.0
	font.allow_system_fallback = false
	font.keep_rounding_remainders = false
	var characters := font.get_supported_chars()
	for character in characters:
		font.render_range(0, Vector2i(SIZE, 0), character.unicode_at(0), character.unicode_at(0))
	var ascent := ceili(font.get_ascent(SIZE))
	var line_height := ceili(font.get_height(SIZE))
	var entries: Array[String] = []
	var images: Array[Image] = []
	var positions: Array[Vector2i] = []
	var cursor := Vector2i(1, 1)
	var row_height := 0
	for character in characters:
		var code := character.unicode_at(0)
		var glyph := font.get_glyph_index(SIZE, code, 0)
		var region := Rect2i(font.get_glyph_uv_rect(0, Vector2i(SIZE, 0), glyph))
		var offset := font.get_glyph_offset(0, Vector2i(SIZE, 0), glyph).round()
		var advance := roundi(font.get_glyph_advance(0, SIZE, glyph).x)
		if cursor.x + region.size.x + 1 > ATLAS_WIDTH:
			cursor = Vector2i(1, cursor.y + row_height + 1)
			row_height = 0
		var texture_index := font.get_glyph_texture_idx(0, Vector2i(SIZE, 0), glyph)
		if texture_index >= 0 and region.has_area():
			var glyph_image := font.get_texture_image(0, Vector2i(SIZE, 0), texture_index).get_region(region)
			glyph_image.convert(Image.FORMAT_RGBA8)
			images.append(glyph_image)
			positions.append(cursor)
		entries.append("char id=%d x=%d y=%d width=%d height=%d xoffset=%d yoffset=%d xadvance=%d page=0 chnl=15" % [
			code, cursor.x, cursor.y, region.size.x, region.size.y, int(offset.x), ascent + int(offset.y), advance])
		cursor.x += region.size.x + 1
		row_height = maxi(row_height, region.size.y)
	var atlas := Image.create(ATLAS_WIDTH, cursor.y + row_height + 1, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(1, 1, 1, 0))
	for i in images.size():
		atlas.blit_rect(images[i], Rect2i(Vector2i.ZERO, images[i].get_size()), positions[i])
	assert(atlas.save_png(OUTPUT + ".png") == OK)
	var file := FileAccess.open(OUTPUT + ".fnt", FileAccess.WRITE)
	file.store_line('info face="Pixelify Sans Bitmap" size=10 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0')
	file.store_line("common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0" % [line_height, ascent, atlas.get_width(), atlas.get_height()])
	file.store_line('page id=0 file="pixelify_10.png"')
	file.store_line("chars count=%d" % entries.size())
	file.store_string("\n".join(entries) + "\n")
	print("Baked Pixelify Sans: %d glyphs, 10px, line height %d." % [entries.size(), line_height])
	quit()
