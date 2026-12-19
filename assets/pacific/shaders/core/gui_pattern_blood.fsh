#version 330
#extension GL_ARB_separate_shader_objects : require

// Menu / loading background, gritty: a dark wall with faint blurry red smears running down it, splatter, a dark
// soaked band along the top with thin ragged drips running down from it, each at its own pace,
// film grain and a soft vignette. Nothing resets: drips fade out slowly while the next is already growing.
// Vertex colour = blood colour + overall alpha, UV = (time, intensity: 1 for the menu, more for loading),
// Sampler0 texel 0/1 = top / bottom wall colour.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

float hash(float n) {
    return fract(sin(n * 127.1) * 43758.5453123);
}

float hash2(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
               mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = p * 2.03 + vec2(17.0, 31.0);
        a *= 0.5;
    }
    return v;
}

// Thin ragged drips, one per column: each slowly lengthens from the band and fades out late in its period
// while the next one (in the same column) is already on its way.
float drips(vec2 p, float t, float bandY, float cell, float seed, float intensity, float px, float lenScale) {
    float id = floor(p.x / cell);
    float cover = 0.0;
    for (int k = -1; k <= 1; k++) {
        float c = id + float(k) + seed;
        float h0 = hash(c * 1.31);
        float h1 = hash(c * 2.17 + 3.0);
        float h2 = hash(c * 3.73 + 7.0);
        float h3 = hash(c * 5.11 + 11.0);
        float cx = (id + float(k) + 0.2 + 0.6 * h1) * cell;
        float w = cell * (0.04 + 0.18 * h2 * h2 * h2) * (0.8 + 0.3 * intensity);
        float speed = (0.015 + 0.07 * h3 * h3) * (0.7 + 0.4 * intensity);
        float maxLen = (0.05 + 0.9 * h0 * h0) * (0.7 + 0.3 * intensity) * lenScale;
        float period = maxLen / speed + 6.0 + 6.0 * h2;
        float ph = t / period + h1;
        float g = floor(ph);
        float f = fract(ph);
        if (hash(c * 3.1 + g * 7.7) >= 0.6) continue;
        float len = min(maxLen, f * period * speed);
        float fade = smoothstep(1.0, 0.7, f) * smoothstep(0.0, 0.05, f + 0.0001);
        float rag = 0.35 + 1.1 * pow(noise(vec2(c * 9.1 + g * 2.3, p.y * 40.0)), 2.0);
        float half_ = w * rag * mix(1.0, 0.4, clamp((p.y - bandY) / max(len, 1e-4), 0.0, 1.0));
        float x = cx + 0.0015 * sin(p.y * 13.0 + c);
        float dx = abs(p.x - x);
        float body = (p.y > bandY - 0.02 && p.y < bandY + len) ? smoothstep(half_ + px * 1.2, half_ - px * 0.3, dx) : 0.0;
        float r = w * 1.1;
        float tip = smoothstep(r + px, r - px, length(vec2(p.x - x, (p.y - bandY - len) * 0.6)));
        cover = max(cover, max(body, tip) * fade);
    }
    return cover;
}

// Splatter: jittered dots of different sizes with short tails downward, drifting down with the smears.
float splatter(vec2 p, float t, float scale, float density, float size, float smear) {
    vec2 g = vec2(p.x, p.y - t * 0.01) * scale;
    vec2 cell = floor(g);
    float h = hash2(cell + vec2(scale, 0.0));
    if (h >= density) return 0.0;
    vec2 jitter = vec2(hash2(cell + vec2(1.7, 9.2)), hash2(cell + vec2(4.4, 2.1)));
    float r = size * (0.3 + 0.7 * hash2(cell + vec2(8.8, 3.3)));
    vec2 l = g - cell - (0.2 + 0.6 * jitter);
    float d = length(vec2(l.x, max(l.y, 0.0) * 0.35 + min(l.y, 0.0)));
    return smoothstep(r, r * 0.5, d);
}

void main() {
    float t = texCoord0.x;
    float intensity = max(texCoord0.y, 0.5);
    vec3 blood = vertexColor.rgb;
    vec3 topColor = texelFetch(Sampler0, ivec2(0, 0), 0).rgb;
    vec3 bottomColor = texelFetch(Sampler0, ivec2(1, 0), 0).rgb;

    // x and y in screen heights, y from the top.
    vec2 p = vec2(gl_FragCoord.x, ScreenSize.y - gl_FragCoord.y) / ScreenSize.y;
    float px = 1.0 / ScreenSize.y;
    vec3 col = mix(topColor, bottomColor, p.y);

    // Blurry smears running down, streaky inside, plus a few blotches.
    float sm = fbm(vec2(p.x * 9.0, p.y * 0.9 - t * 0.05));
    float sm2 = fbm(vec2(p.x * 22.0 + 5.0, p.y * 1.6 - t * 0.08));
    float smear = clamp(smoothstep(0.5, 0.75, sm) * 0.8 + smoothstep(0.55, 0.8, sm2) * 0.5, 0.0, 1.0);
    col = mix(col, blood * 0.55, smear * (0.55 + 0.1 * intensity));
    float core = smoothstep(0.66, 0.82, sm);
    col = mix(col, blood * 0.95, core * 0.5);

    // Splatter, mostly on the smears.
    float s1 = splatter(p, t, 60.0, 0.14, 0.32, smear);
    float s2 = splatter(p, t, 140.0, 0.10, 0.28, smear);
    col = mix(col, blood * 0.85, max(s1, s2) * 0.85);

    // The soaked band the blood comes from, along the very top.
    float sag = pow(fbm(vec2(p.x * 11.0, t * 0.18)), 2.0) * 0.04 + pow(noise(vec2(p.x * 30.0 + 7.0, t * 0.35)), 3.0) * 0.02;
    float bandY = 0.02 + 0.01 * intensity + 0.01 * fbm(vec2(p.x * 6.0, t * 0.05)) + sag;
    float band = smoothstep(bandY + px * 2.0, bandY - px * 0.5, p.y);
    vec3 topShade = mix(blood * 0.55, blood * 0.9, smoothstep(0.0, 0.03, bandY - p.y));
    col = mix(col, topShade, band);

    // Drips run down from the band, each at its own pace and to its own length (some all the way down), so the
    // pour has no straight front; each fades out slowly while the next in its column is already running.
    float d1 = drips(p, t, bandY, 0.011 / sqrt(intensity), 0.0, intensity, px, 1.6);
    float d2 = drips(p + vec2(0.005, 0.0), t * 0.9, bandY, 0.023 / sqrt(intensity), 57.0, intensity, px, 1.6);
    col = mix(col, blood * 0.7, max(d1, d2 * 0.9));

    // Film grain, a soft vignette, and dither so the dark gradients don't band.
    col += (hash2(gl_FragCoord.xy + vec2(t * 61.7, t * 13.1)) - 0.5) * 0.06;
    vec2 v = vec2(p.x / (ScreenSize.x / ScreenSize.y) - 0.5, p.y - 0.5);
    col *= 1.0 - 0.7 * dot(v, v);
    col += (hash2(gl_FragCoord.xy + fract(t)) - 0.5) / 255.0;

    fragColor = vec4(col, vertexColor.a) * ColorModulator;
}
