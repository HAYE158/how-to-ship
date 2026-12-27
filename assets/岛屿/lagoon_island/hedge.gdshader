shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#define HEDGE
#include "island_surface.gdshaderinc"
