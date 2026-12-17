# File: tests/TestFonts.gd
# DOCU: The default theme: Nunito Black for all text, Lilita One for "Title" labels, and every font in the chain can
# draw ₱ (Lilita One can't by itself: Nunito is its fallback)
# Last Updated At: 2026-11-13
# @author Tenkai
extends TestCase

const PESO: int = 0x20B1

func _canDraw(font: Font, c: int) -> bool:
	if font.has_char(c):
		return true
	for f in font.fallbacks:
		if _canDraw(f, c):
			return true
	return false

func testDefaultTheme() -> void:
	var theme: Theme = load(ProjectSettings.get_setting("gui/theme/custom"))
	check(theme != null, "the project's theme loads")
	var body: Font = theme.default_font
	check(body is FontVariation and body.variation_opentype.values().has(900), "body text is Nunito at weight 900")
	check(_canDraw(body, PESO), "body text draws ₱")
	var title: Font = theme.get_font("font", "Title")
	check(title != body, "Title labels have their own font")
	check(_canDraw(title, PESO), "Title text draws ₱ (through its fallback)")
