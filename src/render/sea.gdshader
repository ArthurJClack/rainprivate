shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// The sea as it nearly always is: src/render/sea.gdshaderinc. Not one `discard` in here: with one, a graphics card can't skip what
// lies hidden, and works out all the water under the whole city.
#include "res://src/render/sea.gdshaderinc"
