#version 330
#extension GL_ARB_separate_shader_objects : require

// Rounded outline corners: UV as in gui_pattern_rounded ((0,0) at the corner's centre, length 1 on the
// arc) and only a 1-pixel band just inside the arc is drawn. The straight edges are thin quads with
// UV (0,0), drawn whole.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

void main() {
    float d = length(texCoord0);
    float alpha = 1.0;
    if (d > 0.0) {
        float px = max(fwidth(d), 1e-4);
        // Distance from the band's centre, half a pixel inside the arc, in pixels.
        float band = abs(d - (1.0 - 0.5 * px)) / px;
        alpha = 1.0 - smoothstep(0.5, 1.0, band);
    }
    alpha *= step(-1.0, texture(Sampler0, vec2(0.5)).a);
    if (alpha <= 0.0) discard;
    fragColor = vec4(vertexColor.rgb, vertexColor.a * alpha) * ColorModulator;
}
