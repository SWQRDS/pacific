#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:fog.glsl>
#include <minecraft:dynamictransforms.glsl>

layout(location = 0) in float sphericalVertexDistance;
layout(location = 1) in float cylindricalVertexDistance;
layout(location = 2) in vec4 vertexColor;
layout(location = 3) noperspective in float lineEdge;
layout(location = 4) noperspective in float lineCorePx;
layout(location = 5) noperspective in float lineHalfPx;

layout(location = 0) out vec4 fragColor;

void main() {
    vec4 color = vertexColor * ColorModulator;

    // Zio's coverage (MIT): how much of this pixel the line covers. Solid through the line, then a one-pixel
    // ramp at each edge.
    float distPx = abs(lineEdge) * lineHalfPx;
    color.a *= clamp(lineCorePx + 0.5 - distPx, 0.0, 1.0);

    if (color.a < 0.001) discard;

    // No fog: ESP lines keep their colour in water, lava and powder snow (lava fog turned them red).
    fragColor = color;
}
