#version 330
#extension GL_ARB_separate_shader_objects : require
layout(std140) uniform SkyConfig { vec4 C1; vec4 C2; float T; float S; float Sc; };
layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;
void main() {
    float w = sin(texCoord.x * Sc * 5.0 + T * S) * 0.1;
    float i = smoothstep(0.4, 0.6, texCoord.y + w);
    fragColor = vec4(mix(C1.rgb, vec3(0.0, 1.0, 0.5), i * 0.5), 1.0);
}