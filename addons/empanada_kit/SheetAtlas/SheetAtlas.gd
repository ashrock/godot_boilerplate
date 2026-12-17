# File: addons/empanada_kit/SheetAtlas/SheetAtlas.gd
# DOCU: Turns a pre-packed sheet plus its JSON layout into one AtlasTexture per frame, all sharing the sheet's single
# texture (Tenkai Clash's way: one sheet per group, ids in cell order, append only). tools/make-test-art.py writes
# both files: <name>_sheet.png next to <name>_sheet.json, with {"image", "size", "frames": [{"id", "x", "y", "w", "h"}]}.
# Extra fields on a frame (make-glyph-atlas.py's "advance") become metadata on its AtlasTexture (get_meta).
# Export: JSON isn't a resource, so the game's export preset needs "*.json" in include_filter.
# Last Updated At: 2026-11-12
# @author Tenkai
class_name SheetAtlas
extends RefCounted

# DOCU: Reads <path>.json and the sheet image it names (in the same folder)
# @param json_path: String - res:// path of the layout
# @return: Dictionary - frame id -> AtlasTexture; empty (with an error printed) if either file is missing or bad
# Last Updated At: 2026-11-12
# @author Tenkai
static func open(json_path: String) -> Dictionary:
	var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not layout is Dictionary or not layout.has("image"):
		push_error("SheetAtlas: no layout at %s (in the export, include *.json)" % json_path)
		return {}
	var sheet: Texture2D = load(json_path.get_base_dir().path_join(layout.image))
	if sheet == null:
		push_error("SheetAtlas: no sheet image %s" % layout.image)
		return {}
	return fromLayout(layout, sheet)

# DOCU: The frames of an already-loaded layout and sheet
# @param layout: Dictionary - the parsed JSON
# @param sheet: Texture2D - the sheet
# @return: Dictionary - frame id -> AtlasTexture, in the layout's order
# Last Updated At: 2026-11-12
# @author Tenkai
static func fromLayout(layout: Dictionary, sheet: Texture2D) -> Dictionary:
	var frames := {}
	for f in layout.get("frames", []):
		var tex := AtlasTexture.new()
		tex.atlas = sheet
		tex.region = Rect2(f.x, f.y, f.w, f.h)
		for key in f:  # any extra field (a glyph's "advance") rides along as metadata
			if not key in ["id", "x", "y", "w", "h"]:
				tex.set_meta(key, f[key])
		frames[f.id] = tex
	return frames
