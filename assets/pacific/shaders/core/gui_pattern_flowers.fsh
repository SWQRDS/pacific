#version 330
#extension GL_ARB_separate_shader_objects : require

// ClickGUI EnabledBox: Phobos Lite's flowers pattern on a GUI quad. Vertex colour = Color1 + box
// alpha, UV = (time, scale), Sampler0 texel 0/1 = Color2/Color3. Vertex shader: position_tex_color.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

vec4 color1;
vec4 color2;
vec4 color3;
float time;
float scale;

#define resolution ScreenSize


#define NUM_LAYERS 4.0

float random2d(vec2 coord) {
    return fract(sin(dot(coord.xy, vec2(12.9898, 78.233))) * 43758.5453);
}

float flower(vec2 uv, float size, float a) {
    float c = 0.0;
    vec2 polar = vec2(atan(uv.x, uv.y), length(uv) - size);
    uv = vec2(polar.x / 6.2831 + time * 0.2, polar.y);
    float x = uv.x * a;
    float m = min(fract(x), 1.0 - fract(x));
    c += smoothstep(0.0, 0.1, m * 0.5 + 0.2 - uv.y);
    return c;
}

vec3 Flowerlayout(vec2 uv) {
    vec3 col = vec3(0.0);
    vec2 gv = fract(uv) - 0.5;
    vec2 id = floor(uv);

    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 offs = vec2(x, y);
            float n = random2d(id + offs);
            float size = fract(n * 325.2984);
            float a = clamp(0.1, 8.0, time);
            float star = flower(gv - offs - (vec2(n, fract(n * 10.0)) - 0.5), smoothstep(0.2, 0.1, size) * 0.8, a);
            vec3 color = sin(vec3(0.6, 0.8, 0.2) * fract(n * 6132.6) * 16.2831) * 0.5 + 0.5;
            star *= sin(time * 3.0 + n * 6.2831) + 1.0;
            col += star * size * color;
        }
    }

    return col;
}

vec3 getColor(vec4 centralCol) {
    vec2 uv = (gl_FragCoord.xy * 2.0 - resolution.xy) / resolution.y;
    vec3 col = vec3(0.0);

    for (float i = 0.0; i < 1.0; i += 1.0 / NUM_LAYERS) {
        float t = time * 0.02;
        float depth = fract(i + t);
        float fade = depth * smoothstep(1.0, 0.9, depth);
        float scale = mix(20.0, 0.5, depth);
        col += Flowerlayout(uv * scale + i * 664.4) * fade;
    }

    return col;
}

vec3 pattern() {
    return getColor(vec4(0.0));
}

void main() {
    time = texCoord0.x;
    scale = texCoord0.y;
    color1 = vec4(vertexColor.rgb, 1.0);
    color2 = texelFetch(Sampler0, ivec2(0, 0), 0);
    color3 = texelFetch(Sampler0, ivec2(1, 0), 0);
    fragColor = vec4(pattern(), vertexColor.a) * ColorModulator;
}
