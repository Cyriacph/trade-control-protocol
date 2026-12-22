class_name UIKit
extends RefCounted
## Shared construction helpers for the code-built UI shell.
## Panel law: VOID background, 1px STATE border, mono SystemFont,
## uppercase headers, MONEY only for costs and things that pay.
## State feedback uses palette colors only (no draw-time transforms,
## decisions #024): hover is a LABEL border, pressed is reverse video.

const FONT_NAMES := ["Cascadia Mono", "Consolas", "Menlo", "monospace"]


static func make_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(FONT_NAMES)
	return f


static func panel_style(border: Color = Palette.STATE, margin: float = 8.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.VOID
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_content_margin_all(margin)
	return sb


static func style_panel(p: Control, border: Color = Palette.STATE) -> void:
	p.add_theme_stylebox_override("panel", panel_style(border))


static func label(text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func header(text: String, font: Font) -> Label:
	return label(text.to_upper(), 14, Palette.STATE, font)


static func style_button(b: Button, font: Font, pays: bool = false) -> void:
	## pays=true colors the label MONEY: the button is a cost or a payout.
	var col := Palette.MONEY if pays else Palette.STATE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", Palette.VOID)
	b.add_theme_color_override("font_pressed_color", Palette.VOID)
	b.add_theme_color_override("font_disabled_color", Palette.DIM)
	b.add_theme_stylebox_override("normal", panel_style(Palette.STATE, 4.0))
	b.add_theme_stylebox_override("disabled", panel_style(Palette.DIM, 4.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Reverse-video hover: STATE background, VOID text. Palette colors only.
	var hover: StyleBoxFlat = panel_style(Palette.STATE, 4.0)
	hover.bg_color = Palette.STATE
	b.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = panel_style(Palette.LABEL, 4.0)
	pressed.bg_color = Palette.LABEL
	b.add_theme_stylebox_override("pressed", pressed)
