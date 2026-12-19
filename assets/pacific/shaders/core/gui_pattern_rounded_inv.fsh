#version 330
#extension GL_ARB_separate_shader_objects : require

// Inverse rounded corners (the outside of the arc). UV is the position inside a corner quad, (0,0) at the corner's centre and
// length 1 on the arc, so everything past the arc fades out (anti-aliased with fwidth). Straight
// parts of the rectangle use UV (0,0). Sampler0 is unused.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

void main() {
    float d = length(texCoord0);
    float aa = max(fwidth(d), 1e-4);
    // Inverted: covers what lies outside the quarter circle (corner cut-outs).
    float alpha = smoothstep(1.0 - aa, 1.0, d);
    // Keeps the (unused) sampler live so the pipeline's binding is valid.
    alpha *= step(-1.0, texture(Sampler0, vec2(0.5)).a);
    if (alpha <= 0.0) discard;
    fragColor = vec4(vertexColor.rgb, vertexColor.a * alpha) * ColorModulator;
}
