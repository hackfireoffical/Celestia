#define DIM_NETHER
#include "/lib/voxylight.glsl"

layout(location = 0) out vec4 celestiaLodColor;

void voxy_emitFragment(VoxyFragmentParameters parameters) {
    bool isWater;
    vec4 c = celestiaLod(parameters, isWater);
    if (isWater) c.a = WATER_OPACITY;
    celestiaLodColor = c;
}
