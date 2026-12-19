#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;

layout(location = 2) in vec2 texCoord;
layout(location = 3) out vec4 fragColor;

void main() {
    vec4 tex = texture(Sampler0, texCoord);

    float sweep = tex.r;
    vec3 baseColor = vec3(0.7, 0.3, 1.0);

    fragColor = vec4(baseColor * sweep, sweep);
}