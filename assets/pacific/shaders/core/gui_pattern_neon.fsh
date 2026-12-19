#version 330
#extension GL_ARB_separate_shader_objects : require

// ClickGUI EnabledBox: Phobos Lite's neon pattern on a GUI quad. Vertex colour = Color1 + box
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


const float PI = 3.14159;

vec3 getColor() {
    vec2 uv = gl_FragCoord.xy / resolution;

    float d = 0.0;
    int n = 18;
    vec3 col = vec3(0.);

    for (int i = 0; i < n; i++) {
        float findex = float(i) / float(n);
        float speed = 1.0 + 1.0 - findex;
        vec2 uv2 = vec2(uv.x, min(1., max(0., uv.y + 0.1 * sin(uv.x * 2. * PI + time * speed + findex * 10.1))));
        float offset = 3. * findex * PI + 0.3 * time * (0.2 + findex * 0.3);
        float f = 0.5 * (1. + sin(offset));
        float d = abs(f - uv2.y);
        float fcol = pow(1. - pow(d, 0.4), 3.5 + 4. * 0.5 * (1. + sin(time * (1. + findex) + 4. * findex * PI)));
        float r = 360. * findex * fcol;
        float b = i % 2 == 1 ? fcol * 0.9 : 0.;
        col += vec3(b, fcol * findex, fcol);
    }

    return col;
}

vec3 pattern() {
    return getColor();
}

void main() {
    time = texCoord0.x;
    scale = texCoord0.y;
    color1 = vec4(vertexColor.rgb, 1.0);
    color2 = texelFetch(Sampler0, ivec2(0, 0), 0);
    color3 = texelFetch(Sampler0, ivec2(1, 0), 0);
    fragColor = vec4(pattern(), vertexColor.a) * ColorModulator;
}
