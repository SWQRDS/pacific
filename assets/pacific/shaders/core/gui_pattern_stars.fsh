#version 330
#extension GL_ARB_separate_shader_objects : require

// Default main menu background: a dark night sky with twinkling stars and shooting stars that streak
// across with a glowing head and fading tail. Vertex colour = star colour + alpha, UV.x = time,
// Sampler0 texel 0/1 = top / bottom sky colour.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Field of twinkling points on a grid, one possible star per cell.
float starLayer(vec2 uv, float density, float t) {
    vec2 cell = floor(uv * density);
    vec2 local = fract(uv * density) - 0.5;
    float h = hash(cell);
    if (h > 0.18) return 0.0;
    vec2 offset = vec2(hash(cell + 7.1), hash(cell + 3.7)) - 0.5;
    float d = length(local - offset * 0.7);
    float twinkle = 0.55 + 0.45 * sin(t * (1.0 + h * 6.0) + h * 40.0);
    return smoothstep(0.08, 0.0, d) * twinkle * (0.4 + h * 3.0);
}

// One shooting star per lane: a streak travelling down-right, restarting every period.
float shootingStar(vec2 uv, float lane, float t) {
    float period = 5.0 + hash(vec2(lane, 1.3)) * 6.0;
    float phase = t / period + hash(vec2(lane, 9.1));
    float cycle = floor(phase);
    float k = fract(phase);
    if (k > 0.35) return 0.0;                        // most of the time the lane is empty
    float run = k / 0.35;
    vec2 start = vec2(hash(vec2(lane, cycle)) * 1.6 - 0.9, 0.55 + hash(vec2(cycle, lane)) * 0.3);
    vec2 dir = normalize(vec2(1.0, -0.38 - 0.25 * hash(vec2(lane + cycle, 2.0))));
    vec2 head = start + dir * run * 1.9;
    vec2 rel = uv - head;
    float along = dot(rel, -dir);                     // distance behind the head
    float across = abs(dot(rel, vec2(-dir.y, dir.x)));
    float tail = 0.28;
    if (along < -0.01 || along > tail) return 0.0;
    float width = 0.0016 + 0.0028 * (1.0 - along / tail);
    float streak = smoothstep(width, 0.0, across) * pow(1.0 - along / tail, 2.0);
    float glow = exp(-dot(rel, rel) * 9000.0) * 1.6;
    float fade = smoothstep(0.0, 0.08, run) * smoothstep(1.0, 0.8, run);
    return (streak + glow) * fade;
}

void main() {
    float t = texCoord0.x;
    vec3 starColor = vertexColor.rgb;
    vec3 top = texelFetch(Sampler0, ivec2(0, 0), 0).rgb;
    vec3 bottom = texelFetch(Sampler0, ivec2(1, 0), 0).rgb;

    vec2 screen = gl_FragCoord.xy / ScreenSize;
    vec2 uv = (gl_FragCoord.xy - 0.5 * ScreenSize) / ScreenSize.y;

    vec3 col = mix(bottom, top, screen.y);
    float stars = starLayer(uv + vec2(t * 0.004, 0.0), 22.0, t)
                + starLayer(uv + vec2(t * 0.009, 0.0) + 3.3, 38.0, t * 1.3) * 0.7
                + starLayer(uv + vec2(t * 0.016, 0.0) + 7.7, 64.0, t * 1.7) * 0.45;
    col += starColor * stars;

    float shooting = 0.0;
    for (int i = 0; i < 5; i++) shooting += shootingStar(uv, float(i), t);
    col += mix(starColor, vec3(1.0), 0.5) * shooting;

    fragColor = vec4(col, vertexColor.a) * ColorModulator;
}
