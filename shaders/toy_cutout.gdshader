// The toy look (see toy.gdshaderinc): cut-out shapes from the texture's alpha (ropes, nets, leaves).
shader_type spatial;
render_mode cull_disabled;
#define TOY_CUTOUT
#include "res://shaders/toy.gdshaderinc"
