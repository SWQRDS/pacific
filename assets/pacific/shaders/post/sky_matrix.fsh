#version 330
#extension GL_ARB_separate_shader_objects : require
layout(std140) uniform SkyConfig { vec4 C1; vec4 C2; float T; float S; float Sc; };
layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;
float rand(vec2 co){ return fract(sin(dot(co.xy ,vec2(12.9898,78.233))) * 43758.5453); }
void main() {
    vec2 uv = texCoord * Sc * 10.0;
    uv.y += T * S * rand(vec2(floor(uv.x), 1.0));
    float r = rand(floor(uv));
    vec3 col = vec3(0.0, r > 0.9 ? 1.0 : 0.0, 0.0) * fract(uv.y);
    fragColor = vec4(col, 1.0);
}