extends RefCounted

## Sizes are font EM pixels, not the height of a capital letter.
## See assets/fonts/README.md for the measured grids and Pixelify bitmap bake.
const NATIVE_SIZES := {
	"PressStart2P-Regular.ttf": 8,
	"Silkscreen-Regular.ttf": 8,
	"Tiny5.ttf": 8,
	"tiny_3x5.fnt": 6,
	"pixelify_10.fnt": 10,
}


static func native_size(font: Font) -> int:
	if font is FontVariation:
		return native_size(font.base_font)
	return int(NATIVE_SIZES.get(font.resource_path.get_file(), 0)) if font != null else 0


static func snap_size(font: Font, requested: int) -> int:
	var native := native_size(font)
	if native == 0:
		return requested
	return maxi(1, roundi(float(requested) / native)) * native


static func is_text(control: Node) -> bool:
	return control is Label or control is Button or control is RichTextLabel \
		or control is LineEdit or control is TextEdit


static func apply(control: Control, font: Font, requested := -1) -> void:
	var size_key := "normal_font_size" if control is RichTextLabel else "font_size"
	if requested < 0:
		requested = int(control.get_meta("pixel_design_size", control.get_theme_font_size(size_key)))
	# Keep the design size when switching fonts; never snap an already snapped size.
	control.set_meta("pixel_design_size", requested)
	var pixels := snap_size(font, requested)
	control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if control is RichTextLabel:
		for style in ["normal", "bold", "italics", "bold_italics", "mono"]:
			control.add_theme_font_override(style + "_font", font)
			control.add_theme_font_size_override(style + "_font_size", pixels)
	else:
		control.add_theme_font_override("font", font)
		control.add_theme_font_size_override("font_size", pixels)
	if control is OptionButton:
		var popup: PopupMenu = (control as OptionButton).get_popup()
		var popup_theme := popup.theme.duplicate() as Theme if popup.theme != null else Theme.new()
		popup_theme.default_font = font
		popup_theme.default_font_size = pixels
		popup.theme = popup_theme


static func apply_tree(node: Node, font: Font) -> void:
	if is_text(node):
		apply(node as Control, font)
	# SpinBox creates an internal LineEdit; it needs the same font and pixel size.
	for child in node.get_children(true):
		apply_tree(child, font)
