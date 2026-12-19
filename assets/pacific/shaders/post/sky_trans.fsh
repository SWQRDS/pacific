#version 330
#extension GL_ARB_separate_shader_objects : require
layout(std140) uniform SkyConfig { vec4 C1; vec4 C2; float T; float S; float Sc; };
layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;
void main() {
    float y = texCoord.y;
    vec3 b = vec3(0.35, 0.81, 0.98);
    vec3 p = vec3(0.96, 0.66, 0.72);
    vec3 w = vec3(1.0, 1.0, 1.0);
    vec3 c = b;
    if (y > 0.2 && y <= 0.4) c = p;
    else if (y > 0.4 && y <= 0.6) c = w;
    else if (y > 0.6 && y <= 0.8) c = p;
    else if (y > 0.8) c = b;
    fragColor = vec4(c, 1.0);
}