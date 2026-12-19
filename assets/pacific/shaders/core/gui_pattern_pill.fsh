#version 330
#extension GL_ARB_separate_shader_objects : require

// A pill (a bar with fully rounded ends) anti-aliased all the way round, straight edges included. Each half is
// a quad whose UV is in radius units: v runs -1..1 across the bar, u is -1 at the outer end and grows toward
// the middle. Where u > 0 the edge is straight, so only v counts; below 0 it's the round cap.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

void main() {
    float d = length(vec2(min(texCoord0.x, 0.0), texCoord0.y));
    float aa = max(fwidth(d) * 1.25, 1e-4);
    float alpha = 1.0 - smoothstep(1.0 - aa, 1.0, d);
    // Keeps the (unused) sampler live so the pipeline's binding is valid.
    alpha *= step(-1.0, texture(Sampler0, vec2(0.5)).a);
    if (alpha <= 0.0) discard;
    fragColor = vec4(vertexColor.rgb, vertexColor.a * alpha) * ColorModulator;
}
