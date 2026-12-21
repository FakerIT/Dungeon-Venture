extends RefCounted

# A shared skin for the game HUD and the ledger windows.
const GOLD = Color("#ffd37d")
const LIGHT = Color("#fff4d8")
const INK = Color("#372213")
const TEXT = Color("#e3edfa")
const DIM = Color("#a5bad1")
const MINT = Color("#78e7c8")
const SKY = Color("#8bdbff")
const PINK = Color("#ecbaff")
const RED = Color("#ff9b89")
const EDGE = Color("#354763")
const BASE = Color("#101a2c")
const PANEL = Color("#17243b")
const CLEAR = Color.TRANSPARENT
const GROW = Control.SIZE_EXPAND_FILL
const CENTER = HORIZONTAL_ALIGNMENT_CENTER
const RIGHT = HORIZONTAL_ALIGNMENT_RIGHT

static var strong: SystemFont
static var title_font: SystemFont

static func font_for(names: PackedStringArray, weight: int) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = names
	font.font_weight = weight
	font.hinting = TextServer.HINTING_LIGHT
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return font

static func skin() -> Theme:
	var fonts := PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans SC", "PingFang SC", "Source Han Sans SC", "Noto Sans CJK SC"])
	strong = font_for(fonts, 700)
	title_font = font_for(["Noto Serif SC", "Source Han Serif SC", "SimSun", "Noto Serif CJK SC", "Microsoft YaHei"], 840)
	var t := Theme.new()
	t.default_font = font_for(fonts, 500)
	t.default_font_size = 18
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "TooltipLabel", LIGHT)
	t.set_font_size("font_size", "TooltipLabel", 17)
	t.set_stylebox("panel", "TooltipPanel", box(Color("#091326fa"), Color("#597192"), 5, 12, 8))
	return t

static func box(bg: Color, border := CLEAR, radius := 5, pad_x := 0, pad_y := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(pad_y)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	if border.a > 0:
		style.set_border_width_all(1)
		style.border_color = border
	style.anti_aliasing = radius > 2
	return style

static func add(parent: Node, child: Control, grow: bool = false):
	if grow:
		child.size_flags_horizontal = GROW
	parent.add_child(child)
	return child

static func row(parent: Node, gap := 10, grow := false) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	return add(parent, c, grow)

static func col(parent: Node, gap := 6, grow := false) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	return add(parent, c, grow)

static func panel(parent: Node, style: StyleBoxFlat, grow := false) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", style)
	return add(parent, c, grow)

static func space(parent: Node, w := 0, h := 0, grow := true) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(w,h)
	return add(parent, c, grow)

static func rule(parent: Node, color := EDGE, w := 1, h := 1) -> ColorRect:
	var c := ColorRect.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(w,h)
	c.color = color
	return add(parent, c)

static func label(parent: Node, value: String, sz := 18, color := TEXT, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = value
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color",color)
	if bold:
		l.add_theme_font_override("font", strong)
	return add(parent,l)

static func fit(l: Label) -> Label:
	l.size_flags_horizontal = GROW
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l

static func para(parent: Node, value: String, sz := 18, color := DIM) -> Label:
	var l := label(parent,value,sz,color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", 4)
	return l

static func art(parent: Node, tex: Texture2D, w: int, h := 0) -> TextureRect:
	var c := TextureRect.new()
	c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.custom_minimum_size = Vector2(w, h if h else w)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.texture = tex
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return add(parent, c)

static func btn(parent: Node, value: String, call: Callable, w := 0, h := 43, variant := "", size := 18) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w,h)
	b.text = value
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",size)
	b.add_theme_font_override("font",strong)
	b.add_theme_constant_override("h_separation",7)
	var bg := Color("#1d2d46")
	var line := Color("#445b77")
	var fg := TEXT
	if variant == "gold":
		bg = Color("#f8bc5b")
		line = Color("#ffdf95")
		fg = INK
	elif variant == "mint":
		bg = Color("#164039")
		line = Color("#3a9580")
		fg = MINT
	elif variant == "quiet":
		bg = Color("#101d32e6")
		line = Color("#33445e")
		fg = DIM
	elif variant == "danger":
		bg = Color("#412333")
		line = Color("#a05064")
		fg = RED
	for state in ["normal","hover","pressed","disabled"]:
		var face := bg
		var stroke := line
		var font_color := fg
		match state:
			"hover":
				face = bg.lightened(0.11)
				stroke = line.lightened(0.4)
			"pressed":
				face = bg.darkened(0.16)
				stroke = GOLD
			"disabled":
				face = Color("#162135")
				stroke = Color("#27374c")
				font_color = Color("#75849b")
		var st := box(face,stroke,5,10 if value else 0,0)
		if variant == "gold" and state != "disabled":
			st.shadow_size = 2
			st.shadow_offset = Vector2(0,2)
			st.shadow_color = Color("#985222")
		b.add_theme_stylebox_override(state,st)
		b.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color",font_color)
	if call.is_valid():
		b.pressed.connect(call)
	return add(parent,b)

static func contents(button: Button, pad_x := 10, pad_y := 0) -> HBoxContainer:
	var r := row(button,8)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.offset_left = pad_x
	r.offset_right = -pad_x
	r.offset_top = pad_y
	r.offset_bottom = -pad_y
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func remove_children(c: Node):
	for node in c.get_children():
		c.remove_child(node)
		node.queue_free()

# Small pixel glyphs for the toolbar, kept on the same grid at every window size.
const GLYPHS = {
	"decor":[".....x.....","...xx.xx...",".xx.....xx.","x...xxx...x","x.x.....x.x","x..xx.xx..x","x....x....x","x....x....x",".xx..x..xx.","...xxxxx...",".....x....."],
	"upgrade":["....x.....x","...xxx...xx","..xxxxx...x",".xx.x.xx...","xx..x..xx..","....x......","....x....x.","....x...xxx",".........x.","xxxxxxxxx..","xxxxxxxxx.."],
	"move":[".....x.....","....xxx....","...xxxxx...","..x..x..x..",".xx..x..xx.","xxxxxxxxxxx",".xx..x..xx.","..x..x..x..","...xxxxx...","....xxx....",".....x....."],
	"road":["..x.....x..","..x..x..x..","..x..x..x..",".xx.....xx.",".x.......x.",".x...x...x.",".x...x...x.","xx...x...xx","x.........x","x.........x","x....x....x"],
	"erase":[".......xx..","......xxxx.",".....xx..xx","....xx....x","...xx....xx","..xxxx..xx.",".xx..xxxx..","xx....xx...","x....xx....",".x..xx.....","..xxxxxxxxx"],
	"take":[".....x.....","....xxx....","...xxxxx...","..xx.x.xx..",".....x.....",".....x.....","xx.......xx","xxx.....xxx","x.xxxxxxx.x","x.........x","xxxxxxxxxxx"],
	"undo":["...........","...x.......","..xx.......",".xxxxxxxx..","xxxxxxxxxx.",".xxx.....xx","..xx.....xx","...x.....xx","........xx.",".....xxxx..","..........."],
	"clear":["....xxx....","...x...x...","xxxxxxxxxxx","...........","..x.x.x.x..","..x.x.x.x..","..x.x.x.x..","..x.x.x.x..","..x.....x..","..xxxxxxx..","..........."],
	"heart":["...........",".xxx...xxx.","xxxxx.xxxxx","xxxxxxxxxxx","xxxxxxxxxxx",".xxxxxxxxx.","..xxxxxxx..","...xxxxx...","....xxx....",".....x.....","..........."],
	"attack":["........xxx",".......xxxx","......xxxxx",".....xxxxx.","....xxxxx..",".x.xxxxx...","..xxxxx....","...xxx.....","..xx.xx....","xxx...x....","xx........."],
	"play":["..x........","..xx.......","..xxxx.....","..xxxxxx...","..xxxxxxx..","..xxxxxxxx.","..xxxxxxx..","..xxxxxx...","..xxxx.....","..xx.......","..x........"],
	"flag":["xx.........","xxxxxxxxx..","xxxxxx..xxx","xx..xxxxxxx","xx.....xxxx","xxxxxxx..xx","xx...xxxxxx","xx.........","xx.........","xx.........","xx........."]
}
static var glyph_cache = {}

static func glyph(key:String, color:=DIM) -> Texture2D:
	var code := key+color.to_html()
	if not glyph_cache.has(code):
		var img := Image.create(22,22,false,Image.FORMAT_RGBA8)
		for y in 11:
			for x in 11:
				if GLYPHS[key][y][x] == "x":
					img.fill_rect(Rect2i(x*2,y*2,2,2),color)
		glyph_cache[code] = ImageTexture.create_from_image(img)
	return glyph_cache[code]
