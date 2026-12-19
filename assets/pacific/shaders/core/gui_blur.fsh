#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;

layout(std140) uniform BlurConfig {
    vec4 Info;
    vec4 Params;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main() {
    vec2 resolution = Info.xy;
    vec2 direction = Info.zw;
    float radius = Params.x;

    vec2 uv = texCoord;

    if (radius <= 0.001 || length(direction) <= 0.001) {
        vec4 c = texture(Sampler0, uv);
        fragColor = vec4(c.rgb, 1.0);
        return;
    }

    vec2 texel = 1.0 / resolution;
    vec2 offset = direction * texel * radius;

    vec4 color = vec4(0.0);

    color += texture(Sampler0, uv - offset * 4.0) * 0.05;
    color += texture(Sampler0, uv - offset * 3.0) * 0.09;
    color += texture(Sampler0, uv - offset * 2.0) * 0.12;
    color += texture(Sampler0, uv - offset * 1.0) * 0.15;
    color += texture(Sampler0, uv)                * 0.18;
    color += texture(Sampler0, uv + offset * 1.0) * 0.15;
    color += texture(Sampler0, uv + offset * 2.0) * 0.12;
    color += texture(Sampler0, uv + offset * 3.0) * 0.09;
    color += texture(Sampler0, uv + offset * 4.0) * 0.05;

    fragColor = vec4(color.rgb, 1.0);
}