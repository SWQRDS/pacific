#version 330
#extension GL_ARB_separate_shader_objects : require

// Menu / loading background in the logo's style: a deep navy gradient with three tides rolling along the
// bottom. Back and front tides drift left, the middle one right; each has a slower second swell so the crests
// keep changing shape, a soft lighter crest line and a faint shadow on the tide behind. Edges are
// anti-aliased per pixel, so the motion is sub-pixel smooth.
// Vertex colour alpha = overall alpha, red = 1 for day, 0 for Dark Mode (a near-black navy sky, deep muted tides,
// dimmer crests); UV = (time, speed: 1 for the menu, more for loading).

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

const float TAU = 6.28318530718;

float hash2(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Height of a tide's surface (screen heights from the top) at x.
float surface(float x, float t, float base, float amp, float dir, float offset, float wavelength) {
    float k = TAU * x / wavelength;
    return base
        + amp * sin(k - dir * t * 0.55 + offset)
        + amp * 0.35 * sin(k * 1.9 + dir * t * 0.23 + offset * 2.0);
}

void layer(inout vec3 col, vec2 p, float t, float px, vec3 tide, float base, float amp, float dir, float offset, float wl, float glow) {
    float y = surface(p.x, t, base, amp, dir, offset, wl);
    float d = p.y - y;                                   // > 0 under the surface
    // A soft shadow cast on whatever is behind, just above the crest.
    col = mix(col, col * 0.82, smoothstep(-0.03, 0.0, d) * (1.0 - smoothstep(0.0, px, d)) * 0.6);
    // The tide itself, a little lighter toward its crest.
    vec3 body = mix(tide * 1.06, tide * 0.94, clamp(d / 0.25, 0.0, 1.0));
    col = mix(col, body, smoothstep(-px, px, d));
    // A thin bright crest line.
    float crest = smoothstep(px * 3.0, 0.0, abs(d - px * 1.5));
    col = mix(col, mix(tide, vec3(1.0), 0.45), crest * glow);
}

void main() {
    float speed = max(texCoord0.y, 0.25);
    float t = texCoord0.x * speed;

    // x and y in screen heights, y from the top.
    vec2 p = vec2(gl_FragCoord.x, ScreenSize.y - gl_FragCoord.y) / ScreenSize.y;
    float px = 1.0 / ScreenSize.y;
    float wl = max(ScreenSize.x / ScreenSize.y, 1.0) / 1.5;

    float night = 1.0 - step(0.5, vertexColor.r);
    vec3 skyTop = mix(vec3(0.039, 0.149, 0.345), vec3(0.008, 0.024, 0.063), night);
    vec3 skyBottom = mix(vec3(0.086, 0.345, 0.659), vec3(0.027, 0.086, 0.196), night);
    vec3 col = mix(skyTop, skyBottom, p.y);

    float glow = mix(0.7, 0.35, night);
    layer(col, p, t, px, mix(vec3(0.278, 0.694, 0.890), vec3(0.055, 0.204, 0.329), night), 0.69, 0.040, -1.0, 0.0, wl, glow);
    layer(col, p, t, px, mix(vec3(0.475, 0.835, 0.953), vec3(0.086, 0.318, 0.471), night), 0.78, 0.032,  1.0, 1.7, wl, glow);
    layer(col, p, t, px, mix(vec3(0.784, 0.933, 0.988), vec3(0.157, 0.455, 0.620), night), 0.87, 0.026, -1.0, 3.4, wl, glow);

    // A soft vignette and dither so the gradient doesn't band.
    vec2 v = vec2(p.x / (ScreenSize.x / ScreenSize.y) - 0.5, p.y - 0.5);
    col *= 1.0 - mix(0.35, 0.6, night) * dot(v, v);
    col += (hash2(gl_FragCoord.xy) - 0.5) / 255.0;

    fragColor = vec4(col, vertexColor.a) * ColorModulator;
}
