// File: addons/empanada_kit/BatchedText3D/glyph_solid.gdshader
// DOCU: Icons and HP digits: depth tested and cut at half alpha, so they need no sorting. See billboard_glyph.gdshaderinc.
// Last Updated At: 2026-11-12
// @author Tenkai
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#define SOLID
#include "res://addons/empanada_kit/BatchedText3D/billboard_glyph.gdshaderinc"
