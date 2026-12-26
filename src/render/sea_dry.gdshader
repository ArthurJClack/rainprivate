shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// The sea with boats close by, whose open hulls it stays out of. Dear (see sea.gdshader), so src/view/sea_view.gd takes it only then.
#define BOATS
#include "res://src/render/sea.gdshaderinc"
