#version 330
#extension GL_ARB_separate_shader_objects : require
layout(std140) uniform SkyConfig { vec4 C1; vec4 C2; float T; float S; float Sc; };
layout(location = 0) out vec4 fragColor;
void main() {
    fragColor = C1;
}