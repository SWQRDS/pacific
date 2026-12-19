#version 330
#extension GL_ARB_separate_shader_objects : require

// Main menu "Blob" background: a slowly turning, wobbling liquid blob, raymarched, lit with a soft
// glow. Written for latency (not copied from anywhere). Vertex colour = Color1 (body) + alpha,
// UV.x = time, UV.y = scale (zoom), Sampler0 texel 0/1 = Color2 (rim / glow) / Color3 (background).

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

float time;

mat2 rot(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

// Distance to the blob: a sphere whose surface is pushed in and out by a few travelling waves.
float blob(vec3 p) {
    p.xz *= rot(time * 0.31);
    p.xy *= rot(time * 0.13);
    float waves = sin(2.6 * p.x + time * 0.9) * sin(2.3 * p.y - time * 0.7) * sin(2.9 * p.z + time * 1.1);
    float ripple = sin(4.0 * length(p) - time * 1.6);
    return length(p) - (1.05 + 0.32 * waves + 0.06 * ripple);
}

vec3 normalAt(vec3 p) {
    const vec2 e = vec2(0.002, 0.0);
    return normalize(vec3(
        blob(p + e.xyy) - blob(p - e.xyy),
        blob(p + e.yxy) - blob(p - e.yxy),
        blob(p + e.yyx) - blob(p - e.yyx)));
}

void main() {
    time = texCoord0.x;
    float zoom = max(0.2, texCoord0.y);
    vec3 body = vertexColor.rgb;
    vec3 rim = texelFetch(Sampler0, ivec2(0, 0), 0).rgb;
    vec3 back = texelFetch(Sampler0, ivec2(1, 0), 0).rgb;

    // Centered, aspect-correct screen coordinates.
    vec2 uv = (gl_FragCoord.xy - 0.5 * ScreenSize) / ScreenSize.y;
    vec3 ro = vec3(0.0, 0.0, 3.6 / zoom);
    vec3 rd = normalize(vec3(uv, -1.4));

    float t = 0.0;
    float closest = 1e9;
    bool hit = false;
    for (int i = 0; i < 56; i++) {
        vec3 p = ro + rd * t;
        float d = blob(p);
        closest = min(closest, d);
        if (d < 0.0015) { hit = true; break; }
        t += d * 0.75;
        if (t > 9.0) break;
    }

    // Background: dark vignette in Color3, with a halo in Color2 around the blob.
    float vignette = 1.0 - 0.55 * dot(uv, uv);
    vec3 col = back * vignette;
    col += rim * 0.35 * exp(-6.0 * max(closest, 0.0));

    if (hit) {
        vec3 p = ro + rd * t;
        vec3 n = normalAt(p);
        vec3 light = normalize(vec3(0.6, 0.8, 0.9));
        float diffuse = max(dot(n, light), 0.0);
        float fresnel = pow(1.0 - max(dot(n, -rd), 0.0), 3.0);
        float spec = pow(max(dot(reflect(rd, n), light), 0.0), 24.0);
        col = body * (0.18 + 0.7 * diffuse) + rim * (0.9 * fresnel) + vec3(spec * 0.6);
    }

    fragColor = vec4(col, vertexColor.a) * ColorModulator;
}
