## UiKit — one look for every panel, button, bar and icon: dark leather with a thin brass edge, painted round medallions
## (assets/ui/skill, ic, face; built from the game's own art by tools/art/icons.py and faces.py).
class_name UiKit
extends RefCounted

const INK := Color("#f6eedc")
const DIM := Color("#b9ad94")
const GOLD := Color("#ffd27a")
const BRASS := Color("#a47a3e")
const LEATHER := Color(0.085, 0.066, 0.052, 0.90)
const LEATHER2 := Color(0.150, 0.115, 0.085, 0.95)
const HP := Color("#e2463a")
const XP := Color("#5fb0f0")
const FIRE := Color("#ff9a3a")

static var _cache := {}


static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var p := "res://assets/ui/" + path + ".png"
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_cache[path] = t
	return t


static var _head: Font

## The heavy heading font (Black Han Sans, SIL OFL); Chinese falls back to the text font.
static func head() -> Font:
	if _head == null:
		var f: FontFile = load("res://fonts/BlackHanSans-Game.ttf")
		if f == null:
			return ThemeDB.fallback_font
		f.fallbacks = [ThemeDB.fallback_font]
		_head = f
	return _head


static func skill(id: String) -> Texture2D:
	return tex("skill/" + id)


static func face(cls: String, tier: int) -> Texture2D:
	return tex("face/%s_%d" % [cls, clampi(tier, 1, 3)])


## The panel's box: leather, brass edge, soft shadow.
static func box(bg := LEATHER, edge := BRASS, rad := 12, pad := 10.0, w := 1.5, shadow := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(edge, 0.85)
	s.set_border_width_all(maxi(1, roundi(w)))
	s.set_corner_radius_all(rad)
	s.set_content_margin_all(pad)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = shadow
	s.shadow_offset = Vector2(0, 2)
	s.anti_aliasing = true
	return s


## A button's four looks. main: the one to press (ember orange).
static func style_button(b: Button, main := false, rad := 10, px := 14.0, py := 8.0) -> void:
	var n := box(Color(0.60, 0.27, 0.09, 0.97) if main else LEATHER2, Color("#ffc36a") if main else BRASS, rad, px, 1.5, 5)
	n.content_margin_top = py
	n.content_margin_bottom = py
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = n.bg_color.lightened(0.10)
	h.border_color = Color("#ffd890")
	var p: StyleBoxFlat = n.duplicate()
	p.bg_color = n.bg_color.darkened(0.25)
	p.shadow_size = 1
	var f: StyleBoxFlat = h.duplicate()
	f.set_border_width_all(2)
	var d: StyleBoxFlat = n.duplicate()
	d.bg_color = Color(0.12, 0.11, 0.10, 0.8)
	d.border_color = Color(BRASS, 0.3)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", f)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", Color("#fff3d2"))
	b.add_theme_color_override("font_focus_color", Color("#fff3d2"))
	b.add_theme_color_override("font_disabled_color", Color(DIM, 0.55))


## The look every Control under `c` starts from.
static func theme() -> Theme:
	var t := Theme.new()
	var b := Button.new()
	style_button(b)
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(k, "Button", b.get_theme_stylebox(k))
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_disabled_color"]:
		t.set_color(k, "Button", b.get_theme_color(k))
	b.free()
	t.set_stylebox("panel", "PanelContainer", box())
	t.set_stylebox("panel", "Panel", box())
	t.set_color("font_color", "Label", INK)
	var tip := box(Color(0.06, 0.045, 0.035, 0.97), BRASS, 8, 8.0, 1.0, 4)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", 13)
	for k in ["VScrollBar", "HScrollBar"]:
		var tr := StyleBoxFlat.new()
		tr.bg_color = Color(0, 0, 0, 0.25)
		tr.set_corner_radius_all(4)
		tr.set_content_margin_all(3)
		var g := StyleBoxFlat.new()
		g.bg_color = Color(BRASS, 0.8)
		g.set_corner_radius_all(4)
		var g2: StyleBoxFlat = g.duplicate()
		g2.bg_color = GOLD
		t.set_stylebox("scroll", k, tr)
		t.set_stylebox("grabber", k, g)
		t.set_stylebox("grabber_highlight", k, g2)
		t.set_stylebox("grabber_pressed", k, g2)
	return t


# ---------- drawing on a canvas ----------

static var _plate: StyleBoxFlat

static func plate(c: CanvasItem, r: Rect2, a := 1.0) -> void:
	if _plate == null:
		_plate = box()
	if a < 1.0:
		var s: StyleBoxFlat = _plate.duplicate()
		s.bg_color.a *= a
		s.border_color.a *= a
		c.draw_style_box(s, r)
	else:
		c.draw_style_box(_plate, r)


static var _bars := {}

static func _flat(col: Color, rad: int) -> StyleBoxFlat:
	var k := "%s%d" % [col.to_html(), rad]
	if not _bars.has(k):
		var s := StyleBoxFlat.new()
		s.bg_color = col
		s.set_corner_radius_all(rad)
		s.anti_aliasing = true
		_bars[k] = s
	return _bars[k]


## A bar with depth: dark well, coloured fill with a lit top edge, a pale ghost of what was just lost.
static func bar(c: CanvasItem, r: Rect2, frac: float, col: Color, txt := "", ghost := -1.0, fs := 11) -> void:
	var rad := int(r.size.y / 2.0)
	c.draw_style_box(_flat(Color(0.02, 0.015, 0.01, 0.85), rad + 1), r.grow(1.5))
	frac = clampf(frac, 0.0, 1.0)
	if ghost > frac:
		c.draw_style_box(_flat(Color(1, 0.9, 0.75, 0.75), rad), Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * minf(1.0, ghost)), r.size.y)))
	if frac > 0.002:
		var w := maxf(r.size.y, r.size.x * frac)
		c.draw_style_box(_flat(col.darkened(0.22), rad), Rect2(r.position, Vector2(w, r.size.y)))
		c.draw_style_box(_flat(col, rad), Rect2(r.position, Vector2(w, r.size.y * 0.72)))
		c.draw_style_box(_flat(Color(1, 1, 1, 0.30), maxi(1, rad / 2)), Rect2(r.position + Vector2(rad * 0.7, r.size.y * 0.14), Vector2(maxf(0.0, w - rad * 1.4), maxf(1.0, r.size.y * 0.20))))
	if txt != "":
		text(c, r.get_center() + Vector2(0, fs * 0.36), txt, fs, Color.WHITE, 0.5, 3)


## Outlined text; ax 0 left, 0.5 centred, 1 right of `at`.
static func text(c: CanvasItem, at: Vector2, t: String, fs: int, col := INK, ax := 0.0, ol := 4, maxw := -1.0, heavy := false) -> float:
	var f := head() if heavy else ThemeDB.fallback_font
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at - Vector2((minf(w, maxw) if maxw > 0.0 else w) * ax, 0)
	if ol > 0:
		c.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, maxw, fs, ol, Color(0.03, 0.02, 0.01, 0.85 * col.a))
	c.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, maxw, fs, col)
	return w


## A round medallion with a cooldown sweep. cd 0..1 left, secs shown in the middle, dim for locked ones.
static func medal(c: CanvasItem, at: Vector2, r: float, t: Texture2D, cd := 0.0, secs := 0.0, col := Color.WHITE) -> void:
	c.draw_circle(at + Vector2(0, r * 0.10), r * 1.02, Color(0, 0, 0, 0.35))
	if t != null:
		c.draw_texture_rect(t, Rect2(at - Vector2(r, r) * 1.04, Vector2(r, r) * 2.08), false, col)
	else:
		c.draw_circle(at, r, LEATHER2)
	if cd > 0.005:
		var pts := PackedVector2Array([at])
		var n := maxi(3, int(40 * cd))
		for k in n + 1:
			pts.append(at + Vector2.from_angle(-PI / 2.0 - TAU * cd * k / n) * (r * 0.89))
		if cd >= 0.995:
			c.draw_circle(at, r * 0.89, Color(0.02, 0.02, 0.04, 0.70))
		else:
			c.draw_colored_polygon(pts, Color(0.02, 0.02, 0.04, 0.70))
			c.draw_line(at, at + Vector2.from_angle(-PI / 2.0 - TAU * cd) * (r * 0.89), Color(1, 0.92, 0.7, 0.8), 1.5, true)
		if secs > 0.0:
			var fs := int(r * 0.72)
			text(c, at + Vector2(0, fs * 0.36), "%d" % ceili(secs) if secs >= 1.0 else "%.1f" % secs, fs, Color("#fff0c4"), 0.5, 5, -1.0, true)


## The little cap that shows a key.
static func key(c: CanvasItem, at: Vector2, t: String, fs := 11, on := true) -> void:
	var f := ThemeDB.fallback_font
	var w := maxf(fs + 6.0, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0)
	var r := Rect2(at - Vector2(w, fs + 6.0) / 2.0, Vector2(w, fs + 6.0))
	c.draw_style_box(_flat(Color(0.03, 0.02, 0.015, 0.95), 5), r.grow(1.0))
	c.draw_style_box(_flat(Color("#efe2c4") if on else Color("#8a8270"), 4), r)
	c.draw_string(f, Vector2(r.position.x + (w - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) / 2.0, at.y + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#2a1c0c"))
