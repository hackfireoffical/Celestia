#version 120
/*
 * Celestia — final.fsh
 * Purpose : the display pass. Optional depth of field and camera motion blur,
 *           exposure, tone map, colour grading, gamma, lens effects (vignette,
 *           grain) and the debug views. This is the only stage that writes
 *           display-encoded colour.
 * Author  : Celestia contributors (HackFire). License: MIT.
 */
#include "/lib/settings.glsl"
#include "/lib/common.glsl"
#include "/lib/noise.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/post.glsl"
#include "/lib/color.glsl"

varying vec2 texcoord;

vec3 scene(vec2 uv) { return texture2D(colortex0, clamp(uv, vec2(0.0), vec2(1.0))).rgb; }

/* Distance of a screen sample in blocks. */
float viewDistance(vec2 uv) {
    float d = texture2D(depthtex1, uv).r;
    if (d >= 0.9999) return 512.0;                 // sky: treat as very far
    return length(viewPosFromDepth(uv, d, gbufferProjectionInverse));
}

/* Screen position this sample had in the previous frame (camera only). */
vec2 reproject(vec2 uv) {
    float d = texture2D(depthtex1, uv).r;
    vec3 viewPos = viewPosFromDepth(uv, d, gbufferProjectionInverse);
    vec3 worldPos = mat3(gbufferModelViewInverse) * viewPos;
    vec3 prevWorld = worldPos + (previousCameraPosition - cameraPosition);
    vec4 prevClip = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(prevWorld, 1.0));
    if (prevClip.w <= 0.0) return uv;
    return clamp((prevClip.xy / prevClip.w) * 0.5 + 0.5, vec2(0.001), vec2(0.999));
}

/* Depth of field: golden-angle spiral weighted by each sample's own circle of
 * confusion, so sharp foreground edges do not bleed into the blur. */
vec3 depthOfField(vec2 uv, vec3 center) {
    float depth = viewDistance(uv);
    float focus = viewDistance(vec2(0.5, 0.5)) * mix(0.6, 1.6, DOF_FOCUS);
    float coc = circleOfConfusion(depth, focus, DOF_STRENGTH);
    if (coc < 0.02) return center;

    float rot = ign(gl_FragCoord.xy) * 6.2831853;
    float radius = coc * 0.010;
    vec3 acc = center;
    float wsum = 1.0;
    for (int i = 0; i < 8; i++) {
        vec2 o = diskOffset(i, 8, rot) * radius;
        vec2 suv = clamp(uv + o, vec2(0.001), vec2(0.999));
        float sd = viewDistance(suv);
        // A crisp foreground sample must not be blurred by a distant neighbour.
        float sw = 1.0 - saturate((sd - depth) / max(depth * 0.4, 1.0)) * 0.8;
        acc += scene(suv) * sw;
        wsum += sw;
    }
    return acc / wsum;
}

/* Camera motion blur: five taps along the reprojection trail. */
vec3 motionBlur(vec2 uv, vec3 center) {
    vec2 prev = reproject(uv);
    vec2 delta = (uv - prev) * MOTION_BLUR_STRENGTH;
    if (dot(delta, delta) < 1e-7) return center;
    // Never smear more than a few percent of the screen.
    if (length(delta) > 0.035) delta = normalize(delta) * 0.035;
    vec3 acc = center;
    for (int i = 1; i < 5; i++) {
        acc += scene(uv - delta * (float(i) / 4.0));
    }
    return acc / 5.0;
}

void main() {
    vec2 uv = texcoord;

    /* ---- debug views: cheap, and off by default ---- */
#if DEBUG_VIEW == 1
    gl_FragColor = vec4(texture2D(colortex1, uv).rgb, 1.0);      // world normals
    return;
#elif DEBUG_VIEW == 2
    float d = texture2D(depthtex1, uv).r;
    gl_FragColor = vec4(vec3(pow(d, 8.0)), 1.0);                  // depth
    return;
#elif DEBUG_VIEW == 3
    gl_FragColor = vec4(texture2D(shadowtex1, uv).rrr, 1.0);      // shadow map
    return;
#elif DEBUG_VIEW == 4
    gl_FragColor = vec4(texture2D(colortex1, uv).a * vec3(1.0, 0.7, 0.4), 1.0);  // emissive
    return;
#elif DEBUG_VIEW == 5
    gl_FragColor = vec4(vec3(luma(texture2D(colortex0, uv).rgb)), 1.0);          // luminance
    return;
#elif DEBUG_VIEW == 6
    float mc = texture2D(colortex2, uv).r * 32.0;
    gl_FragColor = vec4(fract(mc * 0.21), fract(mc * 0.47), fract(mc * 0.71), 1.0);
    return;
#elif DEBUG_VIEW == 7
    gl_FragColor = vec4(texture2D(colortex3, uv).rrr, 1.0);       // AO / bloom buffer
    return;
#endif

    vec3 hdr = scene(uv);
#if defined(MOTION_BLUR)
    hdr = motionBlur(uv, hdr);
#endif
#if defined(DOF)
    hdr = depthOfField(uv, hdr);
#endif

    /* ---- exposure and tone mapping ---- */
    float exposure = adaptiveExposure(EXPOSURE);
    vec3 color = presentColor(hdr, exposure, 1.0);

    /* ---- lens ---- */
    // Runtime checks: these values are compile-time constants, so the driver folds
    // the branch away when the option is 0 (#if cannot test floats).
    if (VIGNETTE > 0.0) color *= vignetteFactor(uv, VIGNETTE);
    if (FILM_GRAIN > 0.0) color += filmGrain(uv, FILM_GRAIN, float(frameCounter));

    gl_FragColor = vec4(saturate3(color), 1.0);
}
