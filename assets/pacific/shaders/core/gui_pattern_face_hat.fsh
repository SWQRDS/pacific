#version 330
#extension GL_ARB_separate_shader_objects : require

// A player's hat layer as a smooth circle: UV 0..1 across the quad picks the 8x8 hat of the skin
// (Sampler0) and everything outside the circle fades out, anti-aliased with fwidth.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

void main() {
    vec2 uv = clamp(texCoord0, 0.0, 0.9999);
    ivec2 size = textureSize(Sampler0, 0);
    float scale = float(size.x) / 64.0;
    ivec2 texel = ivec2((vec2(40.0, 8.0) + floor(uv * 8.0)) * scale);
    vec4 c = texelFetch(Sampler0, texel, 0);
    float d = length(texCoord0 - 0.5) * 2.0;
    float aa = max(fwidth(d), 1e-4);
    float m = 1.0 - smoothstep(1.0 - aa, 1.0, d);
    if (c.a < 0.1 || m <= 0.0) discard;
    fragColor = vec4(c.rgb, m) * vertexColor * ColorModulator;
}
