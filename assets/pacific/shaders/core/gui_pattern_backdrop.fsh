#version 330
#extension GL_ARB_separate_shader_objects : require

// Airflow's blur as a GUI element: Sampler0 is the world behind the GUI, already blurred where this is
// drawn (GuiGraphicsUtil.backdropTexture), read at this pixel and multiplied by the vertex colour.
// UV rounds the corners like gui_pattern_rounded: (0,0) inside, length 1 on a corner's arc.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

void main() {
    float d = length(texCoord0);
    float aa = max(fwidth(d), 1e-4);
    float alpha = 1.0 - smoothstep(1.0 - aa, 1.0, d);
    if (alpha <= 0.0) discard;
    vec3 scene = texture(Sampler0, gl_FragCoord.xy / vec2(textureSize(Sampler0, 0))).rgb;
    fragColor = vec4(scene * vertexColor.rgb, vertexColor.a * alpha) * ColorModulator;
}
