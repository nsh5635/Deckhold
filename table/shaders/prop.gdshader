shader_type spatial;
// Coins, brass, glass and wax on the table: the colour is painted on the corners, the UV says how rough and whether metal
render_mode cull_disabled, specular_disabled;
#define KIND 3
#define FILL 1.0
#include "real.gdshaderinc"
