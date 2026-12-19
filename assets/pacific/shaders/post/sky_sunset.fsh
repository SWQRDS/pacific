#version 330
#extension GL_ARB_separate_shader_objects : require
layout(std140) uniform SkyConfig { vec4 C1; vec4 C2; float T; float S; float Sc; };
layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;
void main() {
    vec3 t = vec3(0.1, 0.0, 0.3);
    vec3 b = vec3(1.0, 0.4, 0.0);
    fragColor = vec4(mix(b, t, texCoord.y), 1.0);
}