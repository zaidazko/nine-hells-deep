extends Node

## Runtime UI font picker for menus, ability cards, and the Tab stats sheet.
## F7 toggles the picker overlay. F8 cycles fonts. Choice is saved to settings.

signal font_changed(font: Font)

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION := "ui"
const SETTINGS_KEY := "font_id"
const PIXEL_FONTS := preload("res://ui/pixel_fonts.gd")

const OPTIONS: Array[Dictionary] = [
    {
        "id": "press_start_2p",
        "name": "PRESS START 2P",
        "path": "res://assets/fonts/press_start_2p/PressStart2P-Regular.ttf",
    },
    {
        "id": "silkscreen",
        "name": "SILKSCREEN",
        "path": "res://assets/fonts/hud_candidates/silkscreen/Silkscreen-Regular.ttf",
    },
    {
        "id": "pixelify_sans",
        "name": "PIXELIFY SANS",
        "path": "res://assets/fonts/hud_candidates/pixelifysans/pixelify_10.fnt",
    },
    {
        "id": "tiny5",
        "name": "TINY5",
        "path": "res://assets/fonts/hud_candidates/tiny5/Tiny5.ttf",
    },
]

var _menu_theme: Theme = preload("res://assets/fonts/press_start_2p/menu_theme.tres")

var selected_id: String = "press_start_2p"
var _fonts: Dictionary = {} # id -> Font
var _themed_roots: Array[Control] = []
var _picker: CanvasLayer
var _toast: Label
var _toast_tween: Tween


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    # Below the base resolution even integer stretching would have to shrink pixels.
    get_tree().root.min_size = Vector2i(448, 252)
    for option in OPTIONS:
        var font: Font = load(option.path)
        # Bitmap imports already contain their glyph cache. Changing rasterizer
        # properties clears it, and a bitmap has no outlines to regenerate it.
        if font is FontFile and font.fixed_size == 0:
            font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
            font.hinting = TextServer.HINTING_NONE
            font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
            font.oversampling = 1.0
            font.generate_mipmaps = false
            font.multichannel_signed_distance_field = false
            font.keep_rounding_remainders = false
            font.allow_system_fallback = false
        _fonts[option.id] = font
    _load_settings()
    _apply_all(false)
    _build_picker()


func _input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    if event.keycode == KEY_F7:
        toggle_picker()
        get_viewport().set_input_as_handled()
    elif event.keycode == KEY_F8:
        cycle_next()
        get_viewport().set_input_as_handled()


func option_count() -> int:
    return OPTIONS.size()


func option_names() -> PackedStringArray:
    var names := PackedStringArray()
    for option in OPTIONS:
        names.append(str(option.name))
    return names


func selected_index() -> int:
    for i in OPTIONS.size():
        if OPTIONS[i].id == selected_id:
            return i
    return 0


func current_name() -> String:
    return str(OPTIONS[selected_index()].name)


func current_font() -> Font:
    return _fonts[selected_id] as Font


## One grid unit for body text, two for headings. Tiny5's EM grid is 8px.
func size_for(role: String) -> int:
    return PIXEL_FONTS.native_size(current_font()) * (2 if role == "title" else 1)


func apply_text_font(control: Control, requested := -1, font: Font = null) -> void:
    PIXEL_FONTS.apply(control, current_font() if font == null else font, requested)


func select_by_index(index: int) -> void:
    if index < 0 or index >= OPTIONS.size():
        return
    select_by_id(str(OPTIONS[index].id))


func select_by_id(id: String) -> void:
    if not _fonts.has(id) or selected_id == id:
        _refresh_picker_selection()
        return
    selected_id = id
    _save_settings()
    _apply_all(true)
    _show_toast(current_name())


func cycle_next() -> void:
    select_by_index((selected_index() + 1) % OPTIONS.size())


func register_themed_root(control: Control) -> void:
    if control == null or _themed_roots.has(control):
        return
    _themed_roots.append(control)
    _apply_root(control)


func apply_font_overrides(node: Node) -> void:
    PIXEL_FONTS.apply_tree(node, current_font())


func toggle_picker() -> void:
    if _picker == null:
        return
    _picker.visible = not _picker.visible
    if _picker.visible:
        _refresh_picker_selection()


func _apply_all(emit_signal: bool) -> void:
    var font := current_font()
    _menu_theme.default_font = font
    _menu_theme.default_font_size = size_for("body")
    for i in range(_themed_roots.size() - 1, -1, -1):
        var root := _themed_roots[i]
        if not is_instance_valid(root):
            _themed_roots.remove_at(i)
            continue
        _apply_root(root)
    _refresh_picker_selection()
    if emit_signal:
        font_changed.emit(font)


func _apply_root(control: Control) -> void:
    var font := current_font()
    if control.theme != null:
        control.theme.default_font = font
        control.theme.default_font_size = size_for("body")
        # Reassign so Godot refreshes theme caches on this subtree.
        control.theme = control.theme
    else:
        control.theme = Theme.new()
        control.theme.default_font = font
        control.theme.default_font_size = size_for("body")
    PIXEL_FONTS.apply_tree(control, font)


func _load_settings() -> void:
    var config := ConfigFile.new()
    if config.load(SETTINGS_PATH) != OK:
        return
    var id := str(config.get_value(SETTINGS_SECTION, SETTINGS_KEY, selected_id))
    if _fonts.has(id):
        selected_id = id


func _save_settings() -> void:
    var config := ConfigFile.new()
    config.load(SETTINGS_PATH)
    config.set_value(SETTINGS_SECTION, SETTINGS_KEY, selected_id)
    config.save(SETTINGS_PATH)


func _build_picker() -> void:
    _picker = CanvasLayer.new()
    _picker.layer = 200
    _picker.process_mode = Node.PROCESS_MODE_ALWAYS
    _picker.visible = false
    add_child(_picker)

    var root := Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_STOP
    _picker.add_child(root)

    var dim := ColorRect.new()
    dim.set_anchors_preset(Control.PRESET_FULL_RECT)
    dim.color = Color(0.02, 0.01, 0.03, 0.72)
    dim.mouse_filter = Control.MOUSE_FILTER_STOP
    root.add_child(dim)

    var center := CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(center)

    var panel := PanelContainer.new()
    panel.mouse_filter = Control.MOUSE_FILTER_STOP
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.1, 0.09, 0.12, 0.96)
    panel_style.border_color = Color(0.86, 0.08, 0.24, 1)
    panel_style.set_border_width_all(1)
    panel_style.content_margin_left = 10
    panel_style.content_margin_right = 10
    panel_style.content_margin_top = 8
    panel_style.content_margin_bottom = 8
    panel.add_theme_stylebox_override("panel", panel_style)
    center.add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 6)
    panel.add_child(column)

    var title := Label.new()
    title.text = "UI FONT  (F7 close · F8 cycle)"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    apply_text_font(title, 8)
    title.add_theme_color_override("font_color", Color(0.92, 0.88, 0.85))
    column.add_child(title)

    for i in OPTIONS.size():
        var option: Dictionary = OPTIONS[i]
        var button := Button.new()
        button.name = "Font_%s" % option.id
        button.text = "%s\nHP 100/100  ·  LEVEL UP" % option.name
        button.custom_minimum_size = Vector2(220, 36)
        button.focus_mode = Control.FOCUS_ALL
        apply_text_font(button, 8, _fonts[option.id])
        button.pressed.connect(select_by_index.bind(i))
        column.add_child(button)

    var hint := Label.new()
    hint.text = "Applies to menus, cards, Tab stats"
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    apply_text_font(hint, 8)
    hint.add_theme_color_override("font_color", Color(0.62, 0.6, 0.66))
    column.add_child(hint)

    _toast = Label.new()
    _toast.visible = false
    _toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
    _toast.offset_top = 8
    _toast.offset_bottom = 24
    _toast.offset_left = -120
    _toast.offset_right = 120
    apply_text_font(_toast, 8)
    _toast.add_theme_color_override("font_color", Color(0.95, 0.9, 0.85))
    _toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
    _toast.add_theme_constant_override("shadow_offset_x", 1)
    _toast.add_theme_constant_override("shadow_offset_y", 1)
    _toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var toast_layer := CanvasLayer.new()
    toast_layer.layer = 201
    toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(toast_layer)
    toast_layer.add_child(_toast)

    _refresh_picker_selection()


func _refresh_picker_selection() -> void:
    if _picker == null:
        return
    var font := current_font()
    apply_text_font(_toast, 8, font)
    for label in _picker.find_children("*", "Label", true, false):
        apply_text_font(label as Control, 8, font)
    for child in _picker.find_children("Font_*", "Button", true, false):
        var button := child as Button
        var selected := button.name == "Font_%s" % selected_id
        button.modulate = Color(1.15, 1.05, 1.05) if selected else Color(0.75, 0.75, 0.78)


func _show_toast(text: String) -> void:
    if _toast == null:
        return
    _toast.text = text
    _toast.visible = true
    _toast.modulate.a = 1.0
    if _toast_tween != null:
        _toast_tween.kill()
    _toast_tween = create_tween()
    _toast_tween.tween_interval(0.85)
    _toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.35)
    _toast_tween.tween_callback(func() -> void:
        _toast.visible = false
        _toast.modulate.a = 1.0
    )
