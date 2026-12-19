#version 330
#extension GL_ARB_separate_shader_objects : require

// ClickGUI EnabledBox: Phobos Lite's circle pattern on a GUI quad. Vertex colour = Color1 + box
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
#define steps (scale * 20.0)

vec4 wave(vec2 pos, vec4 col1, vec4 col2) {
    return mix(col1, col2, sin((distance(vec2(0), pos) - time * 60.0) / steps) * 0.5 + 0.5);
}

vec3 pattern() {
    return wave(gl_FragCoord.xy, color1, color2).rgb;
}

void main() {
    time = texCoord0.x;
    scale = texCoord0.y;
    color1 = vec4(vertexColor.rgb, 1.0);
    color2 = texelFetch(Sampler0, ivec2(0, 0), 0);
    color3 = texelFetch(Sampler0, ivec2(1, 0), 0);
    fragColor = vec4(pattern(), vertexColor.a) * ColorModulator;
}
