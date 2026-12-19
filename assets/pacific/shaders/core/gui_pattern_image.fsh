#version 330
#extension GL_ARB_separate_shader_objects : require

// ClickGUI EnabledBox: Phobos Lite's texture (image) pattern on a GUI quad. Vertex colour = Color1 + box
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



// Image: the picture covers the screen (cropped, not stretched) and the box shows its part of it.
vec3 pattern() {
    vec2 size = vec2(textureSize(Sampler0, 0));
    float screen = ScreenSize.x / ScreenSize.y;
    float image = size.x / size.y;
    vec2 uv = gl_FragCoord.xy / ScreenSize;
    uv.y = 1.0 - uv.y;
    if (screen > image) uv.y = (uv.y - 0.5) * image / screen + 0.5;
    else uv.x = (uv.x - 0.5) * screen / image + 0.5;
    return texture(Sampler0, uv).rgb * vertexColor.rgb;
}

void main() {
    fragColor = vec4(pattern(), vertexColor.a) * ColorModulator;
}
